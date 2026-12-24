import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:chkobba_tn/core/constants/game_constants.dart';
import 'package:chkobba_tn/features/ai/ai_engine/ai_legal_move_generator.dart';
import 'package:chkobba_tn/features/ai/ai_engine/chkobba_feature_encoder.dart';
import 'package:chkobba_tn/features/game/domain/entities/card.dart';
import 'package:chkobba_tn/features/game/domain/entities/game_state.dart';
import 'package:chkobba_tn/features/game/domain/entities/player.dart';

Card _cardFromId(String id) {
  final parts = id.split('_');
  return Card.fromRankAndSuit(int.parse(parts[0]), parts[1]);
}

void main() {
  group('ChkobbaFeatureEncoder invariants & schema parity', () {
    test(
        'separates rank from capture value and maps canonical indices 0..39 uniquely',
        () {
      final indices = <int>{};
      for (final card in Deck.createFullDeck()) {
        indices.add(ChkobbaFeatureEncoder.cardIndex(card));
      }
      expect(indices.length, 40);
      expect(indices.reduce((a, b) => a < b ? a : b), 0);
      expect(indices.reduce((a, b) => a > b ? a : b), 39);

      // Queen (rank 12, value 8) vs Jack (rank 11, value 9) vs King (rank 13, value 10)
      final queenHearts = Card.fromRankAndSuit(12, GameConstants.hearts);
      final jackHearts = Card.fromRankAndSuit(11, GameConstants.hearts);
      final kingHearts = Card.fromRankAndSuit(13, GameConstants.hearts);
      expect(ChkobbaFeatureEncoder.cardIndex(jackHearts), 7);
      expect(ChkobbaFeatureEncoder.cardIndex(queenHearts), 8);
      expect(ChkobbaFeatureEncoder.cardIndex(kingHearts), 9);

      expect(queenHearts.value, 8);
      expect(jackHearts.value, 9);
      expect(kingHearts.value, 10);
    });

    test(
        'produces bit-for-bit identical encodings regardless of hidden deck or opponent hand',
        () {
      final fullDeck = Deck.createFullDeck();
      final p0Hand = fullDeck.sublist(0, 3);
      final p1Hand = fullDeck.sublist(3, 6);
      final table = fullDeck.sublist(6, 10);
      final remDeck = fullDeck.sublist(10);

      final now = DateTime(2026);
      final stateA = GameState(
        gameId: 'hidden_test_a',
        phase: GamePhase.playing,
        players: [
          Player.ai(id: 'ai', aiDifficulty: GameConstants.aiMedium).copyWith(
            hand: p0Hand,
            isCurrentTurn: true,
          ),
          Player.human(id: 'human', name: 'H').copyWith(
            hand: p1Hand,
            isCurrentTurn: false,
          ),
        ],
        currentPlayerIndex: 0,
        tableCards: table,
        deck: remDeck,
        captureHistory: const [],
        targetScore: 21,
        roundNumber: 1,
        startTime: now,
        lastActionTime: now,
      );

      // Replace hidden deck order and hidden opponent hand completely with same sizes
      final hiddenShuffled = List<Card>.from(remDeck.reversed);
      final differentOppHand = List<Card>.from(p1Hand.reversed);
      final stateB = stateA.copyWith(
        deck: hiddenShuffled,
        players: [
          stateA.players[0],
          stateA.players[1].copyWith(hand: differentOppHand),
        ],
      );

      final gen = AiLegalMoveGenerator();
      final movesA = gen.generateForState(stateA);
      final movesB = gen.generateForState(stateB);

      expect(movesA.length, movesB.length);
      for (var i = 0; i < movesA.length; i++) {
        final vecA = ChkobbaFeatureEncoder.encodeCandidateForState(
          state: stateA,
          candidate: movesA[i],
        );
        final vecB = ChkobbaFeatureEncoder.encodeCandidateForState(
          state: stateB,
          candidate: movesB[i],
        );
        expect(vecA.length, ChkobbaFeatureEncoder.featureDim);
        expect(vecA, vecB);
        for (final v in vecA) {
          expect(v.isFinite, isTrue);
        }
      }
    });

    test(
        'matches Python training encoder bit-for-bit across all golden_vectors_v1 cases',
        () {
      final fixtureFile = File(
        'test/features/ai/fixtures/golden_vectors_v1.json',
      );
      expect(
        fixtureFile.existsSync(),
        isTrue,
        reason:
            'golden_vectors_v1.json must be exported from Python training pipeline',
      );

      final payload =
          jsonDecode(fixtureFile.readAsStringSync()) as Map<String, dynamic>;
      expect(payload['schema_version'], ChkobbaFeatureEncoder.schemaVersion);
      expect(payload['feature_dim'], ChkobbaFeatureEncoder.featureDim);

      final gen = AiLegalMoveGenerator();
      final cases = payload['cases'] as List<dynamic>;
      expect(cases.length, greaterThanOrEqualTo(5));

      for (final rawCase in cases) {
        final caseMap = rawCase as Map<String, dynamic>;
        final caseName = caseMap['name'] as String;
        final stateJson = caseMap['state'] as Map<String, dynamic>;

        final hand = [
          for (final id in stateJson['hand'] as List<dynamic>)
            _cardFromId(id as String),
        ];
        final table = [
          for (final id in stateJson['table'] as List<dynamic>)
            _cardFromId(id as String),
        ];
        final myCaptured = [
          for (final id in stateJson['my_captured'] as List<dynamic>)
            _cardFromId(id as String),
        ];
        final oppCaptured = [
          for (final id in stateJson['opp_captured'] as List<dynamic>)
            _cardFromId(id as String),
        ];
        final oppHandSize = stateJson['opp_hand_size'] as int;
        final deckSize = stateJson['deck_size'] as int;
        final isFinalMove = stateJson['is_final_move'] as bool;
        final myChkobbas = stateJson['my_chkobbas'] as int;
        final oppChkobbas = stateJson['opp_chkobbas'] as int;
        final myScore = stateJson['my_score'] as int;
        final oppScore = stateJson['opp_score'] as int;
        final targetScore = stateJson['target_score'] as int;

        final dartCandidates = gen.generate(
          hand: hand,
          tableCards: table,
          isFinalMove: isFinalMove,
        );

        final expectedCandidates = caseMap['candidates'] as List<dynamic>;
        expect(
          dartCandidates.length,
          expectedCandidates.length,
          reason: 'Candidate count mismatch in golden case "$caseName"',
        );

        for (var ci = 0; ci < dartCandidates.length; ci++) {
          final cand = dartCandidates[ci];
          final exp = expectedCandidates[ci] as Map<String, dynamic>;

          expect(cand.playedCard.id, exp['played_card'], reason: caseName);
          expect(
            cand.capturedCards.map((c) => c.id).toList(),
            exp['captured_cards'],
            reason: caseName,
          );
          expect(cand.isChkobba, exp['is_chkobba'], reason: caseName);

          final encoded = ChkobbaFeatureEncoder.encodeObservable(
            myHand: hand,
            tableCards: table,
            capturedByPlayer: [myCaptured, oppCaptured],
            handSizes: [hand.length, oppHandSize],
            deckSize: deckSize,
            isFinalMove: isFinalMove,
            chkobbas: [myChkobbas, oppChkobbas],
            scores: [myScore, oppScore],
            targetScore: targetScore,
            playerIndex: 0,
            candidate: cand,
          );

          final expFeats = (exp['features'] as List<dynamic>)
              .map((v) => (v as num).toDouble())
              .toList();
          expect(encoded.length, expFeats.length);

          for (var fi = 0; fi < encoded.length; fi++) {
            expect(
              (encoded[fi] - expFeats[fi]).abs(),
              lessThan(1e-5),
              reason: 'Feature mismatch at case=$caseName cand=$ci index=$fi',
            );
          }
        }
      }
    });
  });
}
