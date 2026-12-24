import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:chkobba_tn/core/constants/game_constants.dart';
import 'package:chkobba_tn/features/ai/ai_engine/ai_legal_move_generator.dart';
import 'package:chkobba_tn/features/ai/ai_engine/ai_personality.dart';
import 'package:chkobba_tn/features/ai/ai_engine/ai_player.dart';
import 'package:chkobba_tn/features/ai/ai_engine/chkobba_feature_encoder.dart';
import 'package:chkobba_tn/features/ai/ai_engine/chkobba_model_runner.dart';
import 'package:chkobba_tn/features/ai/ai_engine/public_match_tracker.dart';
import 'package:chkobba_tn/features/game/domain/entities/card.dart';
import 'package:chkobba_tn/features/game/domain/entities/game_state.dart';
import 'package:chkobba_tn/features/game/domain/entities/player.dart';
import 'package:chkobba_tn/features/game/domain/usecases/initialize_game_usecase.dart';
import 'package:chkobba_tn/features/game/domain/usecases/validate_capture_usecase.dart';
import 'package:chkobba_tn/features/game/presentation/providers/game_provider.dart';
import 'package:chkobba_tn/features/reactions/domain/ai_reaction_policy.dart';
import 'package:chkobba_tn/features/reactions/domain/reaction_models.dart';

Card _c(int rank, String suit) => Card.fromRankAndSuit(rank, suit);

class _FakeModelRunner implements ChkobbaModelRunner {
  bool _loaded = false;

  @override
  bool get isLoaded => _loaded;

  @override
  String? get loadError => null;

  @override
  String get runtimeBackend => 'fake_test_runner';

  @override
  Future<void> initialize({
    String assetPath = ChkobbaModelRunner.defaultModelAssetPath,
  }) async {
    _loaded = true;
  }

  @override
  Future<List<double>> scoreCandidates(List<Float32List> featureBatch) async {
    return [
      for (final vec in featureBatch)
        vec[149] * 1.2 + vec[154] * 1.1 + vec[150] * 0.4 - vec[158] * 0.8,
    ];
  }

  @override
  Future<void> dispose() async {
    _loaded = false;
  }
}

void main() {
  group('AI Intelligence, 2v2 Feature Encoding & Reaction Policy', () {
    test(
        'PublicMatchTracker counts only seen cards and never leaks opponent hand into unseen pool',
        () {
      final state =
          InitializeGameUseCase().createQuickGameVsAI(playerName: 'Me');
      final tracker =
          PublicMatchTracker.fromObservableState(state, playerIndex: 1);

      // AI hand (3) + table (4) + 0 captured = 7 observable -> 33 cards remain unseen
      expect(tracker.seenCardIds.length, 7);
      expect(tracker.unseenPool.length, 33);
      for (final oppCard in state.players[0].hand) {
        expect(tracker.seenCardIds.contains(oppCard.id), isFalse);
      }
    });

    test(
        'ChkobbaFeatureEncoder produces finite 160-dim vectors for both 1v1 and 2v2 states',
        () {
      final init = InitializeGameUseCase();
      final state1v1 = init.createQuickGameVsAI(playerName: 'Human');
      final generator = AiLegalMoveGenerator();
      final moves1v1 = generator.generateForState(state1v1);
      final vec = ChkobbaFeatureEncoder.encodeCandidateForState(
        state: state1v1,
        candidate: moves1v1.first,
      );

      expect(vec.length, ChkobbaFeatureEncoder.featureDim);
      expect(ChkobbaFeatureEncoder.schemaVersion, 'chkobba_feature_v1');
      expect(vec.every((v) => v.isFinite), isTrue);

      final state2v2 = init.createTeamGameVsAI(
        playerName: 'H1',
        partnerName: 'H2',
      );
      final moves2v2 = generator.generateForState(state2v2);
      final vec2v2 = ChkobbaFeatureEncoder.encodeCandidateForState(
        state: state2v2,
        candidate: moves2v2.first,
      );
      expect(vec2v2.length, 160);
      expect(vec2v2.every((v) => v.isFinite), isTrue);
    });

    test(
        'All 4 AI tiers select strictly legal moves and Expert captures 7♦ in endgame',
        () async {
      final now = DateTime(2026, 12, 14, 12, 0);
      final state = GameState(
        gameId: 'ai_endgame_test',
        players: [
          Player.human(id: 'human', name: 'Human').copyWith(
            hand: [_c(2, 'clubs')],
            isCurrentTurn: false,
          ),
          Player.ai(
            id: 'ai',
            name: 'Expert AI',
            aiDifficulty: GameConstants.aiExpert,
          ).copyWith(
            hand: [_c(7, 'hearts'), _c(3, 'spades')],
            isCurrentTurn: true,
          ),
        ],
        currentPlayerIndex: 1,
        tableCards: [_c(7, 'diamonds'), _c(3, 'clubs')],
        deck: const [],
        captureHistory: const [],
        phase: GamePhase.playing,
        startTime: now,
        lastActionTime: now,
      );

      final validate = ValidateCaptureUseCase();
      for (final tier in GameConstants.aiDifficulties) {
        final ai = AIPlayer(
          difficulty: tier,
          personality: AiPersonality.competitive,
          validateCaptureUseCase: validate,
          modelRunner: _FakeModelRunner(),
        );
        await ai.initializeModel();
        final decision = await ai.selectMoveAsync(state);
        final legal = validate.isValidCapture(
          playedCard: decision.card,
          selectedCards: decision.captureCards,
          tableCards: state.tableCards,
          playerHand: state.players[1].hand,
        );
        expect(legal, isTrue, reason: 'Illegal move for tier $tier');
        if (tier == GameConstants.aiExpert) {
          expect(decision.card.rank, 7);
          expect(
            decision.captureCards
                .any((c) => c.rank == 7 && c.suit == 'diamonds'),
            isTrue,
          );
        }
        await ai.dispose();
      }
    });

    test(
        'AIReactionPolicy respects disabled setting, deduplication, cooldown, and critical triggers',
        () {
      var now = DateTime(2026, 12, 14, 12, 0, 0);
      final policy = AIReactionPolicy(
        minCooldown: const Duration(seconds: 8),
        nowProvider: () => now,
      );
      final state =
          InitializeGameUseCase().createQuickGameVsAI(playerName: 'Player');

      final chkobbaOutcome = TurnOutcome(
        sessionId: 1,
        turnEpoch: 1,
        playedCard: _c(5, 'hearts'),
        capturedCards: [_c(5, 'clubs')],
        isCapture: true,
        isChkobba: true,
        byAI: true,
        isTimeoutAutoPlay: false,
        roundEnded: false,
        gameEnded: false,
      );

      expect(
        policy.evaluateTurnOutcome(
          outcome: chkobbaOutcome,
          state: state,
          personality: AiPersonality.confident,
          reactionsEnabled: false,
        ),
        isNull,
      );

      final reaction = policy.evaluateTurnOutcome(
        outcome: chkobbaOutcome,
        state: state,
        personality: AiPersonality.confident,
        reactionsEnabled: true,
      );
      expect(reaction, ReactionId.celebration);

      // Deduplicates same turnEpoch
      expect(
        policy.evaluateTurnOutcome(
          outcome: chkobbaOutcome,
          state: state,
          personality: AiPersonality.confident,
          reactionsEnabled: true,
        ),
        isNull,
      );

      // Non-critical event blocked during cooldown window
      now = now.add(const Duration(seconds: 3));
      final captureOutcome = TurnOutcome(
        sessionId: 1,
        turnEpoch: 2,
        playedCard: _c(2, 'hearts'),
        capturedCards: [_c(2, 'clubs')],
        isCapture: true,
        isChkobba: false,
        byAI: false,
        isTimeoutAutoPlay: false,
        roundEnded: false,
        gameEnded: false,
      );
      expect(
        policy.evaluateTurnOutcome(
          outcome: captureOutcome,
          state: state,
          personality: AiPersonality.playful,
          reactionsEnabled: true,
        ),
        isNull,
      );
    });
  });
}
