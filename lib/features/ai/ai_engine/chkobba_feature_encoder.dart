import 'dart:math' as math;
import 'dart:typed_data';

import '../../../core/constants/game_constants.dart';
import '../../game/domain/entities/card.dart';
import '../../game/domain/entities/game_state.dart';
import 'ai_legal_move_generator.dart';

/// Observable state + candidate-action encoder matching `chkobba_feature_v1`
/// (`ai_training/config/feature_schema_v1.json`) bit-for-bit.
///
/// Strictly forbids reading hidden deck cards or opponents' hidden hands.
class ChkobbaFeatureEncoder {
  static const String schemaVersion = 'chkobba_feature_v1';
  static const int featureDim = 160;

  static final Map<String, int> _canonicalIndexById = _buildCanonicalIndex();

  static Map<String, int> _buildCanonicalIndex() {
    final map = <String, int>{};
    var idx = 0;
    for (final suit in GameConstants.allSuits) {
      for (final rank in GameConstants.allRanks) {
        map['${rank}_$suit'] = idx++;
      }
    }
    return map;
  }

  /// Canonical deck index `0..39` matching Python `chkobba_env.ALL_CARDS`.
  static int cardIndex(Card card) {
    final idx = _canonicalIndexById[card.id] ??
        _canonicalIndexById['${card.rank}_${card.suit}'];
    if (idx == null) {
      throw ArgumentError('Unknown Chkobba card: ${card.id}');
    }
    return idx;
  }

  /// Encode [GameState] for the current player + single legal [candidate].
  static Float32List encodeCandidateForState({
    required GameState state,
    required AiCandidateMove candidate,
  }) {
    final players = state.players;
    final pIdx = state.currentPlayerIndex;
    final me = state.currentPlayer;

    if (state.isTeamMode) {
      final myTeam = state.getTeamForPlayer(me.id);
      final oppTeam = state.teams.firstWhere((t) => t.id != myTeam?.id);
      if (myTeam != null) {
        final mySynced = myTeam.syncFromPlayers(players);
        final oppSynced = oppTeam.syncFromPlayers(players);
        final nextOppIdx = (pIdx + 1) % players.length;
        return encodeObservable(
          myHand: me.hand,
          tableCards: state.tableCards,
          capturedByPlayer: [mySynced.capturedCards, oppSynced.capturedCards],
          handSizes: [me.hand.length, players[nextOppIdx].hand.length],
          deckSize: state.deckSize,
          isFinalMove: state.isFinalMoveForCurrentPlay,
          chkobbas: [mySynced.chkobbas, oppSynced.chkobbas],
          scores: [mySynced.score, oppSynced.score],
          targetScore: state.targetScore,
          playerIndex: 0,
          candidate: candidate,
        );
      }
    }

    return encodeObservable(
      myHand: me.hand,
      tableCards: state.tableCards,
      capturedByPlayer: [for (final p in players) p.capturedCards],
      handSizes: [for (final p in players) p.hand.length],
      deckSize: state.deckSize,
      isFinalMove: state.isFinalMoveForCurrentPlay,
      chkobbas: [for (final p in players) p.chkobbas],
      scores: [for (final p in players) p.score],
      targetScore: state.targetScore,
      playerIndex: pIdx,
      candidate: candidate,
    );
  }

  /// Encode strictly observable fields + [candidate] into `Float32List(160)`.
  static Float32List encodeObservable({
    required List<Card> myHand,
    required List<Card> tableCards,
    required List<List<Card>> capturedByPlayer,
    required List<int> handSizes,
    required int deckSize,
    required bool isFinalMove,
    required List<int> chkobbas,
    required List<int> scores,
    required int targetScore,
    required int playerIndex,
    required AiCandidateMove candidate,
  }) {
    final features = Float32List(featureDim);
    final playerCount = capturedByPlayer.length;
    if (playerCount < 2) {
      throw ArgumentError('Chkobba encoder requires at least 2 players');
    }

    // 0..39: Controlled player's own hand multi-hot
    for (final card in myHand) {
      features[cardIndex(card)] = 1.0;
    }

    // 40..79: Visible table cards multi-hot
    for (final card in tableCards) {
      features[40 + cardIndex(card)] = 1.0;
    }

    // 80..119: Publicly captured cards multi-hot (union of all captured piles)
    final allCapturedIndices = <int>{};
    for (final pile in capturedByPlayer) {
      for (final card in pile) {
        final idx = cardIndex(card);
        features[80 + idx] = 1.0;
        allCapturedIndices.add(idx);
      }
    }

    // Aggregate self vs rival statistics (1v1 exact; multi-player uses max rival)
    final nextOppIdx = (playerIndex + 1) % playerCount;
    final myPile = capturedByPlayer[playerIndex];
    final myCaptured = myPile.length;
    final myDiamonds = myPile.where((c) => c.isDiamond).length;
    final mySevens = myPile.where((c) => c.isSeven).length;
    final mySixes = myPile.where((c) => c.isSix).length;
    final myHas7D = myPile.any((c) => c.isSevenOfDiamonds);

    var oppMaxCaptured = 0;
    var oppMaxDiamonds = 0;
    var oppMaxSevens = 0;
    var oppMaxSixes = 0;
    var oppHas7D = false;
    var oppMaxChkobbas = 0;
    var oppMaxScore = 0;
    var firstOpp = true;

    for (var i = 0; i < playerCount; i++) {
      if (i == playerIndex) continue;
      final pile = capturedByPlayer[i];
      final cap = pile.length;
      final dias = pile.where((c) => c.isDiamond).length;
      final sevens = pile.where((c) => c.isSeven).length;
      final sixes = pile.where((c) => c.isSix).length;
      final has7d = pile.any((c) => c.isSevenOfDiamonds);

      if (firstOpp) {
        oppMaxCaptured = cap;
        oppMaxDiamonds = dias;
        oppMaxSevens = sevens;
        oppMaxSixes = sixes;
        oppHas7D = has7d;
        oppMaxChkobbas = chkobbas[i];
        oppMaxScore = scores[i];
        firstOpp = false;
      } else {
        oppMaxCaptured = math.max(oppMaxCaptured, cap);
        oppMaxDiamonds = math.max(oppMaxDiamonds, dias);
        oppMaxSevens = math.max(oppMaxSevens, sevens);
        oppMaxSixes = math.max(oppMaxSixes, sixes);
        oppHas7D = oppHas7D || has7d;
        oppMaxChkobbas = math.max(oppMaxChkobbas, chkobbas[i]);
        oppMaxScore = math.max(oppMaxScore, scores[i]);
      }
    }

    final tableSum = tableCards.fold<int>(0, (sum, c) => sum + c.value);

    // 120..139: Observable game context (20 dims)
    features[120] = myHand.length / 3.0;
    features[121] = handSizes[nextOppIdx] / 3.0;
    features[122] = math.min(tableCards.length, 12) / 12.0;
    features[123] = math.min(deckSize, 30) / 30.0;
    features[124] = deckSize == 0 ? 1.0 : 0.0;
    features[125] = isFinalMove ? 1.0 : 0.0;
    features[126] = myCaptured / 40.0;
    features[127] = oppMaxCaptured / 40.0;
    features[128] = myDiamonds / 10.0;
    features[129] = oppMaxDiamonds / 10.0;
    features[130] = mySevens / 4.0;
    features[131] = oppMaxSevens / 4.0;
    features[132] = mySixes / 4.0;
    features[133] = oppMaxSixes / 4.0;
    features[134] = myHas7D ? 1.0 : (oppHas7D ? -1.0 : 0.0);
    features[135] = math.min(chkobbas[playerIndex], 5) / 5.0;
    features[136] = math.min(oppMaxChkobbas, 5) / 5.0;
    features[137] = ((scores[playerIndex] - oppMaxScore) / 21.0)
        .clamp(-1.0, 1.0)
        .toDouble();
    features[138] =
        ((targetScore - math.max(scores[playerIndex], oppMaxScore)) / 31.0)
            .clamp(0.0, 1.0)
            .toDouble();
    features[139] = math.min(tableSum, 30) / 30.0;

    // Observable seen-card histogram across myHand + tableCards + capturedByPlayer
    final seenIndices = <int>{...allCapturedIndices};
    final seenByValue = List<int>.filled(11, 0);
    for (final c in myHand) {
      seenIndices.add(cardIndex(c));
      seenByValue[c.value] += 1;
    }
    for (final c in tableCards) {
      seenIndices.add(cardIndex(c));
      seenByValue[c.value] += 1;
    }
    for (final pile in capturedByPlayer) {
      for (final c in pile) {
        seenByValue[c.value] += 1;
      }
    }
    final unseenTotal = 40 - seenIndices.length;

    final played = candidate.playedCard;
    final captured = candidate.capturedCards;
    final isCapture = captured.isNotEmpty;
    final gained = isCapture ? <Card>[played, ...captured] : const <Card>[];
    final capturedIds = <int>{for (final c in captured) cardIndex(c)};
    final postTable = <Card>[
      for (final c in tableCards)
        if (!capturedIds.contains(cardIndex(c))) c,
      if (!isCapture) played,
    ];
    final postTableSum = postTable.fold<int>(0, (sum, c) => sum + c.value);

    final gainedDiamonds = gained.where((c) => c.isDiamond).length;
    final gainedSevens = gained.where((c) => c.isSeven).length;
    final gainedSixes = gained.where((c) => c.isSix).length;
    final gained7D = gained.any((c) => c.isSevenOfDiamonds);

    double sweepRisk = 0.0;
    if (postTable.isNotEmpty &&
        postTableSum >= 1 &&
        postTableSum <= 10 &&
        handSizes[nextOppIdx] > 0 &&
        unseenTotal > 0) {
      final unseenMatching = math.max(0, 4 - seenByValue[postTableSum]);
      sweepRisk = unseenMatching / unseenTotal;
    }

    final cartaFlip = (isCapture &&
            myCaptured <= oppMaxCaptured &&
            myCaptured + gained.length > oppMaxCaptured)
        ? 1.0
        : 0.0;
    final dinariFlip = (isCapture &&
            myDiamonds <= oppMaxDiamonds &&
            myDiamonds + gainedDiamonds > oppMaxDiamonds)
        ? 1.0
        : 0.0;
    final bermilaBefore = mySevens > oppMaxSevens ||
        (mySevens == oppMaxSevens && mySixes > oppMaxSixes);
    final after7s = mySevens + gainedSevens;
    final after6s = mySixes + gainedSixes;
    final bermilaAfter = after7s > oppMaxSevens ||
        (after7s == oppMaxSevens && after6s > oppMaxSixes);
    final bermilaFlip =
        (isCapture && !bermilaBefore && bermilaAfter) ? 1.0 : 0.0;
    final leadFlipScore = (cartaFlip + dinariFlip + bermilaFlip) / 3.0;

    // 140..159: Candidate action + immediate observable post-action consequences
    features[140] = played.value / 10.0;
    features[141] = played.isDiamond ? 1.0 : 0.0;
    features[142] = played.isSeven ? 1.0 : 0.0;
    features[143] = played.isSix ? 1.0 : 0.0;
    features[144] = played.isSevenOfDiamonds ? 1.0 : 0.0;
    features[145] = seenByValue[played.value] / 4.0;
    features[146] = isCapture ? 1.0 : 0.0;
    features[147] = captured.length == 1 ? 1.0 : 0.0;
    features[148] = captured.length >= 2 ? 1.0 : 0.0;
    features[149] = candidate.isChkobba ? 1.0 : 0.0;
    features[150] = math.min(gained.length, 10) / 10.0;
    features[151] = math.min(gainedDiamonds, 6) / 6.0;
    features[152] = gainedSevens / 4.0;
    features[153] = gainedSixes / 4.0;
    features[154] = gained7D ? 1.0 : 0.0;
    features[155] = math.min(postTable.length, 12) / 12.0;
    features[156] =
        (postTable.isNotEmpty && postTableSum >= 1 && postTableSum <= 10)
            ? 1.0
            : 0.0;
    features[157] = math.min(postTableSum, 30) / 30.0;
    features[158] = sweepRisk;
    features[159] = leadFlipScore;

    return features;
  }

  /// Encode a list of legal [candidates] for [state] as batch `[N, 160]`.
  static List<Float32List> encodeBatchForState({
    required GameState state,
    required List<AiCandidateMove> candidates,
  }) {
    return [
      for (final c in candidates)
        encodeCandidateForState(state: state, candidate: c),
    ];
  }
}
