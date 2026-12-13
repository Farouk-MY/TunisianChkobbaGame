import 'dart:math' as math;
import 'dart:typed_data';

import '../../game/domain/entities/card.dart';
import '../../game/domain/entities/game_state.dart';
import 'ai_legal_move_generator.dart';
import 'chkobba_feature_encoder.dart';
import 'chkobba_model_runner.dart';

/// Observable-only tactical evaluator & bounded determinized lookahead helper.
///
/// Used directly as the rule-compliant fallback when LiteRT is unavailable
/// and as the 2-ply opponent-response search engine for `Hard` / `Expert` tiers.
/// Never reads `GameState.deck` card identities or opponent hidden hands.
class AiTacticalEvaluator {
  static double _tanh(double x) {
    if (x > 20) return 1.0;
    if (x < -20) return -1.0;
    final e2x = math.exp(2.0 * x);
    return (e2x - 1.0) / (e2x + 1.0);
  }

  static int _comb(int n, int k) {
    if (k < 0 || k > n) return 0;
    if (k == 0 || k == n) return 1;
    final r = math.min(k, n - k);
    var res = 1;
    for (var i = 1; i <= r; i++) {
      res = (res * (n - r + i)) ~/ i;
    }
    return res;
  }

  static double _probOpponentSweeps(
    int unseenTotal,
    int unseenMatching,
    int oppHandSize,
  ) {
    if (oppHandSize <= 0 || unseenMatching <= 0 || unseenTotal <= 0) {
      return 0.0;
    }
    final cappedMatch = math.min(unseenMatching, unseenTotal);
    if (oppHandSize > unseenTotal - cappedMatch) {
      return 1.0;
    }
    final denom = _comb(unseenTotal, oppHandSize);
    if (denom <= 0) return 0.0;
    final noHit = _comb(unseenTotal - cappedMatch, oppHandSize) / denom;
    return (1.0 - noHit).clamp(0.0, 1.0);
  }

  /// Continuous estimate of expected `(myRoundPoints - oppRoundPoints)`.
  static double roundEquity({
    required List<Card> myCaptured,
    required List<Card> oppCaptured,
    required int myChkobbas,
    required int oppChkobbas,
    required List<Card> tableCards,
    required List<Card> unseenCards,
  }) {
    var eq = (myChkobbas - oppChkobbas).toDouble();

    if (myCaptured.any((c) => c.isSevenOfDiamonds)) {
      eq += 1.0;
    } else if (oppCaptured.any((c) => c.isSevenOfDiamonds)) {
      eq -= 1.0;
    }

    final mc = myCaptured.length;
    final oc = oppCaptured.length;
    final remCards = tableCards.length + unseenCards.length;
    if (mc >= 21) {
      eq += 1.0;
    } else if (oc >= 21) {
      eq -= 1.0;
    } else {
      eq += _tanh((mc - oc) / math.max(3.0, remCards * 0.35));
    }

    final md = myCaptured.where((c) => c.isDiamond).length;
    final od = oppCaptured.where((c) => c.isDiamond).length;
    final remD = tableCards.where((c) => c.isDiamond).length +
        unseenCards.where((c) => c.isDiamond).length;
    if (md >= 6) {
      eq += 1.0;
    } else if (od >= 6) {
      eq -= 1.0;
    } else {
      eq += _tanh((md - od) / math.max(1.5, remD * 0.55));
    }

    final m7 = myCaptured.where((c) => c.isSeven).length;
    final o7 = oppCaptured.where((c) => c.isSeven).length;
    final m6 = myCaptured.where((c) => c.isSix).length;
    final o6 = oppCaptured.where((c) => c.isSix).length;
    if (m7 >= 3 || (m7 == 2 && o7 == 2 && m6 >= 3)) {
      eq += 1.0;
    } else if (o7 >= 3 || (o7 == 2 && m7 == 2 && o6 >= 3)) {
      eq -= 1.0;
    } else {
      final bermDiff = (m7 - o7) * 1.4 + (m6 - o6) * 0.35;
      eq += _tanh(bermDiff / 1.8);
    }

    return eq;
  }

  /// Compute a 1-ply observable-only tactical utility score for [candidate].
  ///
  /// Fixes CHK-022 (correctly penalizes risky/high-leverage drops rather than
  /// subtracting `card.value`) and respects exact Chkobba scoring priorities.
  static double tacticalScoreCandidate({
    required GameState state,
    required AiCandidateMove candidate,
  }) {
    final pIdx = state.currentPlayerIndex;
    final oppIdx = (pIdx + 1) % state.playerCount;
    final me = state.players[pIdx];
    final opp = state.players[oppIdx];

    return _tacticalScoreRaw(
      myHand: me.hand,
      myCaptured: me.capturedCards,
      oppCaptured: opp.capturedCards,
      myChkobbas: me.chkobbas,
      oppChkobbas: opp.chkobbas,
      tableCards: state.tableCards,
      allCapturedCards: [for (final p in state.players) ...p.capturedCards],
      totalHandCardsAllPlayers:
          state.players.fold<int>(0, (sum, p) => sum + p.hand.length),
      oppHandSize: opp.hand.length,
      deckSize: state.deckSize,
      candidate: candidate,
    );
  }

  static double _tacticalScoreRaw({
    required List<Card> myHand,
    required List<Card> myCaptured,
    required List<Card> oppCaptured,
    required int myChkobbas,
    required int oppChkobbas,
    required List<Card> tableCards,
    required List<Card> allCapturedCards,
    required int totalHandCardsAllPlayers,
    required int oppHandSize,
    required int deckSize,
    required AiCandidateMove candidate,
  }) {
    final unseen = AiLegalMoveGenerator.observableUnseenCards(
      myHand: myHand,
      tableCards: tableCards,
      allCapturedCards: allCapturedCards,
    );
    final seenByVal = List<int>.filled(11, 0);
    for (final c in myHand) {
      seenByVal[c.value] += 1;
    }
    for (final c in tableCards) {
      seenByVal[c.value] += 1;
    }
    for (final c in allCapturedCards) {
      seenByVal[c.value] += 1;
    }

    final played = candidate.playedCard;
    final captured = candidate.capturedCards;
    final capturedIds = {for (final c in captured) c.id};
    final postTable = <Card>[
      for (final c in tableCards)
        if (!capturedIds.contains(c.id)) c,
      if (!candidate.isCapture) played,
    ];

    final postMyCaptured = candidate.isCapture
        ? <Card>[...myCaptured, played, ...captured]
        : myCaptured;
    final postMyChk = myChkobbas + (candidate.isChkobba ? 1 : 0);

    final baseEq = roundEquity(
      myCaptured: postMyCaptured,
      oppCaptured: oppCaptured,
      myChkobbas: postMyChk,
      oppChkobbas: oppCaptured == myCaptured ? postMyChk : oppChkobbas,
      tableCards: postTable,
      unseenCards: unseen,
    );

    final postSum = postTable.fold<int>(0, (sum, c) => sum + c.value);
    final remHandsAfter = totalHandCardsAllPlayers - 1;
    final nextOppIsFinal = deckSize == 0 && remHandsAfter == 1;

    var riskPenalty = 0.0;
    if (postTable.isNotEmpty &&
        postSum >= 1 &&
        postSum <= 10 &&
        oppHandSize > 0 &&
        unseen.isNotEmpty) {
      final unseenMatch = math.max(0, 4 - seenByVal[postSum]);
      final pSweep = _probOpponentSweeps(unseen.length, unseenMatch, oppHandSize);
      var sweepCardBonus = 0.16 * postTable.length;
      if (postTable.any((c) => c.isSevenOfDiamonds)) {
        sweepCardBonus += 0.90;
      }
      sweepCardBonus += 0.18 * postTable.where((c) => c.isDiamond).length;
      sweepCardBonus += 0.28 * postTable.where((c) => c.isSeven).length;
      final chkRisk = nextOppIsFinal ? 0.0 : 0.95;
      riskPenalty = pSweep * (chkRisk + sweepCardBonus);
    }

    var tacticalAdj = 0.0;
    if (!candidate.isCapture) {
      if (myHand.any((c) => c.id != played.id && c.value == played.value)) {
        tacticalAdj -= 0.04;
      }
      if (played.isSevenOfDiamonds) {
        tacticalAdj -= 0.85;
      } else if (played.isSeven) {
        tacticalAdj -= 0.25;
      } else if (played.isDiamond) {
        tacticalAdj -= 0.12;
      }
      tacticalAdj += 0.04 * seenByVal[played.value];
      if (postSum > 10) {
        tacticalAdj += 0.08;
      }
    } else {
      if (played.isSevenOfDiamonds ||
          captured.any((c) => c.isSevenOfDiamonds)) {
        tacticalAdj += 0.25;
      }
    }

    return baseEq - riskPenalty + tacticalAdj;
  }

  /// Select best legal candidate using [modelRunner] (when loaded) + bounded
  /// observable-only 2-ply determinized opponent-response lookahead.
  static Future<AiCandidateMove> selectWithDeterminizedSearch({
    required GameState state,
    required List<AiCandidateMove> legalMoves,
    required AiLegalMoveGenerator moveGenerator,
    required ChkobbaModelRunner modelRunner,
    required int determinizations,
    required math.Random random,
    int maxBudgetMs = 80,
  }) async {
    if (legalMoves.length == 1) return legalMoves.first;

    final nnPriors = await _scoreWithFallback(
      state: state,
      legalMoves: legalMoves,
      modelRunner: modelRunner,
    );

    final pIdx = state.currentPlayerIndex;
    final oppIdx = (pIdx + 1) % state.playerCount;
    final me = state.players[pIdx];
    final opp = state.players[oppIdx];
    final oppHandSize = opp.hand.length;

    final allCaptured = [for (final p in state.players) ...p.capturedCards];
    final unseenPool = AiLegalMoveGenerator.observableUnseenCards(
      myHand: me.hand,
      tableCards: state.tableCards,
      allCapturedCards: allCaptured,
    );

    if (oppHandSize <= 0 || unseenPool.length < oppHandSize) {
      return _argmaxCandidate(legalMoves, nnPriors);
    }

    final exactKnown =
        state.deckSize == 0 && unseenPool.length == oppHandSize;
    final nDet = exactKnown ? 1 : math.min(determinizations, 8);
    final sampledHands = <List<Card>>[];
    if (exactKnown) {
      sampledHands.add(unseenPool);
    } else {
      for (var d = 0; d < nDet; d++) {
        final copy = List<Card>.from(unseenPool)..shuffle(random);
        sampledHands.add(copy.take(oppHandSize).toList());
      }
    }

    final totalHandsBefore =
        state.players.fold<int>(0, (sum, p) => sum + p.hand.length);
    final remHandsAfter = totalHandsBefore - 1;
    final oppIsFinal = state.deckSize == 0 && remHandsAfter == 1;

    // Collect batched opponent-reply features across candidates & determinizations
    // under the computation budget so LiteRT runs once in ~1ms.
    final stopwatch = Stopwatch()..start();
    final batchFeatures = <Float32List>[];
    final batchSlices = <({int candIdx, int sampleIdx, int count, List<double> fallbackScores})>[];

    for (var ci = 0; ci < legalMoves.length; ci++) {
      if (stopwatch.elapsedMilliseconds >= maxBudgetMs) break;
      final mv = legalMoves[ci];
      final capIds = {for (final c in mv.capturedCards) c.id};
      final tableAfter = <Card>[
        for (final c in state.tableCards)
          if (!capIds.contains(c.id)) c,
        if (!mv.isCapture) mv.playedCard,
      ];
      final myCapAfter = mv.isCapture
          ? <Card>[...me.capturedCards, mv.playedCard, ...mv.capturedCards]
          : me.capturedCards;
      final myChkAfter = me.chkobbas + (mv.isChkobba ? 1 : 0);
      final myHandAfterLen = me.hand.length - 1;

      final capturedByPlayerAfter = [
        for (var pi = 0; pi < state.playerCount; pi++)
          pi == pIdx ? myCapAfter : state.players[pi].capturedCards,
      ];
      final handSizesAfter = [
        for (var pi = 0; pi < state.playerCount; pi++)
          if (pi == pIdx) myHandAfterLen else state.players[pi].hand.length,
      ];
      final chkobbasAfter = [
        for (var pi = 0; pi < state.playerCount; pi++)
          pi == pIdx ? myChkAfter : state.players[pi].chkobbas,
      ];
      final scores = [for (final p in state.players) p.score];

      for (var si = 0; si < sampledHands.length; si++) {
        final oppHand = sampledHands[si];
        final oppMoves = moveGenerator.generate(
          hand: oppHand,
          tableCards: tableAfter,
          isFinalMove: oppIsFinal,
        );
        final fallback = <double>[
          for (final om in oppMoves)
            _tacticalScoreRaw(
              myHand: oppHand,
              myCaptured: opp.capturedCards,
              oppCaptured: myCapAfter,
              myChkobbas: opp.chkobbas,
              oppChkobbas: myChkAfter,
              tableCards: tableAfter,
              allCapturedCards: [for (final pile in capturedByPlayerAfter) ...pile],
              totalHandCardsAllPlayers: remHandsAfter,
              oppHandSize: myHandAfterLen,
              deckSize: state.deckSize,
              candidate: om,
            ),
        ];

        if (modelRunner.isLoaded) {
          for (final om in oppMoves) {
            batchFeatures.add(
              ChkobbaFeatureEncoder.encodeObservable(
                myHand: oppHand,
                tableCards: tableAfter,
                capturedByPlayer: capturedByPlayerAfter,
                handSizes: [
                  for (var pi = 0; pi < state.playerCount; pi++)
                    pi == oppIdx ? oppHand.length : handSizesAfter[pi],
                ],
                deckSize: state.deckSize,
                isFinalMove: oppIsFinal,
                chkobbas: chkobbasAfter,
                scores: scores,
                targetScore: state.targetScore,
                playerIndex: oppIdx,
                candidate: om,
              ),
            );
          }
        }
        batchSlices.add((
          candIdx: ci,
          sampleIdx: si,
          count: oppMoves.length,
          fallbackScores: fallback,
        ));
      }
    }

    List<double>? nnOppAllScores;
    if (modelRunner.isLoaded && batchFeatures.isNotEmpty) {
      try {
        final raw = await modelRunner.scoreCandidates(batchFeatures);
        if (raw.length == batchFeatures.length &&
            raw.every((v) => v.isFinite)) {
          nnOppAllScores = raw;
        }
      } catch (_) {
        nnOppAllScores = null;
      }
    }

    final oppPenaltiesSum = List<double>.filled(legalMoves.length, 0.0);
    final oppPenaltiesCount = List<int>.filled(legalMoves.length, 0);
    var offset = 0;

    for (final slice in batchSlices) {
      final sliceScores = nnOppAllScores != null
          ? nnOppAllScores.sublist(offset, offset + slice.count)
          : slice.fallbackScores;
      offset += slice.count;
      final bestOpp = sliceScores.reduce(math.max);
      oppPenaltiesSum[slice.candIdx] += -bestOpp;
      oppPenaltiesCount[slice.candIdx] += 1;
    }

    final finalScores = <double>[
      for (var i = 0; i < legalMoves.length; i++)
        oppPenaltiesCount[i] > 0
            ? 0.55 * nnPriors[i] +
                0.45 * (oppPenaltiesSum[i] / oppPenaltiesCount[i])
            : nnPriors[i],
    ];

    return _argmaxCandidate(legalMoves, finalScores);
  }

  /// Synchronous 1-ply scoring path (using loaded runner if omitted, fallback otherwise).
  static Future<List<double>> _scoreWithFallback({
    required GameState state,
    required List<AiCandidateMove> legalMoves,
    required ChkobbaModelRunner modelRunner,
  }) async {
    if (modelRunner.isLoaded) {
      try {
        final encoded = ChkobbaFeatureEncoder.encodeBatchForState(
          state: state,
          candidates: legalMoves,
        );
        final scores = await modelRunner.scoreCandidates(encoded);
        if (scores.length == legalMoves.length &&
            scores.every((v) => v.isFinite)) {
          return scores;
        }
      } catch (_) {
        // Fall through cleanly to tactical fallback if inference fails.
      }
    }
    return [
      for (final mv in legalMoves)
        tacticalScoreCandidate(state: state, candidate: mv),
    ];
  }

  static AiCandidateMove _argmaxCandidate(
    List<AiCandidateMove> legalMoves,
    List<double> scores,
  ) {
    var bestIdx = 0;
    var bestVal = scores[0];
    for (var i = 1; i < legalMoves.length; i++) {
      if (scores[i] > bestVal) {
        bestVal = scores[i];
        bestIdx = i;
      }
    }
    return legalMoves[bestIdx];
  }
}
