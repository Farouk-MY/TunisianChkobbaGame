import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:chkobba_tn/core/constants/game_constants.dart';
import 'package:chkobba_tn/features/ai/ai_engine/ai_player.dart';
import 'package:chkobba_tn/features/ai/ai_engine/chkobba_model_runner.dart';
import 'package:chkobba_tn/features/game/domain/entities/card.dart';
import 'package:chkobba_tn/features/game/domain/entities/game_state.dart';
import 'package:chkobba_tn/features/game/domain/entities/player.dart';
import 'package:chkobba_tn/features/game/domain/usecases/calculate_score_usecase.dart';
import 'package:chkobba_tn/features/game/domain/usecases/initialize_game_usecase.dart';
import 'package:chkobba_tn/features/game/domain/usecases/play_card_usecase.dart';
import 'package:chkobba_tn/features/game/domain/usecases/validate_capture_usecase.dart';
import 'package:chkobba_tn/features/game/presentation/providers/game_provider.dart';

class _GoldenReplayMockRunner implements ChkobbaModelRunner {
  final Map<String, double> scoreByKey = {};
  int batchCalls = 0;
  bool _loaded = false;

  _GoldenReplayMockRunner.fromFixture(Map<String, dynamic> goldenJson) {
    for (final rawCase in goldenJson['cases'] as List<dynamic>) {
      final c = rawCase as Map<String, dynamic>;
      for (final rawCand in c['candidates'] as List<dynamic>) {
        final cand = rawCand as Map<String, dynamic>;
        final feats = (cand['features'] as List<dynamic>)
            .map((e) => (e as num).toDouble().toStringAsFixed(4))
            .join(',');
        scoreByKey[feats] = (cand['tflite_score'] as num).toDouble();
      }
    }
  }

  @override
  bool get isLoaded => _loaded;

  @override
  String get runtimeBackend => 'golden_replay_mock';

  @override
  String? get loadError => null;

  @override
  Future<void> initialize({
    String assetPath = ChkobbaModelRunner.defaultModelAssetPath,
  }) async {
    _loaded = true;
  }

  @override
  Future<List<double>> scoreCandidates(List<Float32List> featureBatch) async {
    batchCalls++;
    return [
      for (final vec in featureBatch)
        scoreByKey[vec.map((e) => e.toStringAsFixed(4)).join(',')] ??
            (vec[149] * 1.2 + vec[154] * 1.1 + vec[150] * 0.4 - vec[158] * 0.8),
    ];
  }

  @override
  Future<void> dispose() async {
    _loaded = false;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final validateCapture = ValidateCaptureUseCase();
  final calculateScore = CalculateScoreUseCase();
  final playCard = PlayCardUseCase(
    validateCaptureUseCase: validateCapture,
    calculateScoreUseCase: calculateScore,
  );

  group('AI legality, turn boundaries, and difficulty behavior', () {
    test(
        'all difficulty tiers respect single-match priority & mandatory capture',
        () async {
      final sevenH = Card.fromRankAndSuit(7, GameConstants.hearts);
      final sevenC = Card.fromRankAndSuit(7, GameConstants.clubs);
      final fourD = Card.fromRankAndSuit(4, GameConstants.diamonds);
      final threeS = Card.fromRankAndSuit(3, GameConstants.spades);
      final now = DateTime(2026);

      final state = GameState(
        gameId: 'priority_check',
        phase: GamePhase.playing,
        players: [
          Player.ai(id: 'ai', aiDifficulty: GameConstants.aiHard).copyWith(
            hand: [sevenH],
            isCurrentTurn: true,
          ),
          Player.human(id: 'h', name: 'H').copyWith(
            hand: [Card.fromRankAndSuit(1, GameConstants.hearts)],
          ),
        ],
        currentPlayerIndex: 0,
        tableCards: [sevenC, fourD, threeS],
        deck: const [],
        captureHistory: const [],
        targetScore: 21,
        roundNumber: 1,
        startTime: now,
        lastActionTime: now,
      );

      for (final diff in [
        GameConstants.aiEasy,
        GameConstants.aiMedium,
        GameConstants.aiHard,
        GameConstants.aiExpert,
      ]) {
        final ai = AIPlayer(
          difficulty: diff,
          random: Random(7),
          validateCaptureUseCase: validateCapture,
        );
        final move = await ai.selectMoveAsync(state);
        expect(move.card, sevenH, reason: diff);
        expect(move.captureCards, [sevenC],
            reason: 'Must take single 7C in $diff');
        expect(
          validateCapture.isValidCapture(
            playedCard: move.card,
            selectedCards: move.captureCards,
            tableCards: state.tableCards,
            playerHand: state.currentPlayer.hand,
          ),
          isTrue,
        );
        await ai.dispose();
      }
    });

    test(
        'AI refuses to act when game is over, not playing, or out of cards; GameProvider enforces AI turn',
        () async {
      final now = DateTime(2026);
      final finished = GameState(
        gameId: 'ended',
        phase: GamePhase.gameEnd,
        players: [
          Player.ai(id: 'ai').copyWith(
            hand: [Card.fromRankAndSuit(1, GameConstants.hearts)],
            score: 21,
          ),
          Player.human(id: 'h', name: 'H').copyWith(score: 15),
        ],
        currentPlayerIndex: 0,
        tableCards: const [],
        deck: const [],
        captureHistory: const [],
        winnerPlayerId: 'ai',
        targetScore: 21,
        roundNumber: 3,
        startTime: now,
        lastActionTime: now,
      );

      final ai = AIPlayer(difficulty: GameConstants.aiMedium);
      expect(() => ai.selectMove(finished), throwsStateError);
      expect(() => ai.selectMoveAsync(finished), throwsStateError);

      final roundEnd =
          finished.copyWith(phase: GamePhase.roundEnd, clearWinner: true);
      expect(() => ai.selectMoveAsync(roundEnd), throwsStateError);

      // GameProvider does not act on human turn
      final provider = GameProvider(
        initializeGameUseCase: InitializeGameUseCase(),
        playCardUseCase: playCard,
        validateCaptureUseCase: validateCapture,
      );
      await provider.startQuickGameVsAI(
        playerName: 'Amina',
        aiDifficulty: GameConstants.aiMedium,
      );
      expect(provider.gameState!.isHumanTurn, isTrue);
      expect(provider.isAiModelLoaded, isTrue,
          reason: provider.aiModelLoadError);
      expect(
        provider.aiActiveBackend,
        anyOf('litert_xnnpack', 'litert_cpu'),
      );
      final snapshotBefore = provider.gameState;
      await provider.playAITurn();
      expect(provider.gameState, snapshotBefore);

      provider.dispose();
      await ai.dispose();
    });

    test(
        'Easy, Medium, and Hard execute distinctly (Easy skips NN, Medium uses 1-ply NN, Hard adds bounded search)',
        () async {
      final goldenFile =
          File('test/features/ai/fixtures/golden_vectors_v1.json');
      final goldenJson =
          jsonDecode(goldenFile.readAsStringSync()) as Map<String, dynamic>;

      final easyRunner = _GoldenReplayMockRunner.fromFixture(goldenJson);
      final medRunner = _GoldenReplayMockRunner.fromFixture(goldenJson);
      final hardRunner = _GoldenReplayMockRunner.fromFixture(goldenJson);

      final cardPlayed = Card.fromRankAndSuit(5, GameConstants.spades);
      final safeNine = Card.fromRankAndSuit(11, GameConstants.clubs); // value=9
      final now = DateTime(2026);
      final state = GameState(
        gameId: 'tier_diff',
        phase: GamePhase.playing,
        players: [
          Player.ai(id: 'ai', aiDifficulty: GameConstants.aiHard).copyWith(
            hand: [cardPlayed, safeNine],
            isCurrentTurn: true,
          ),
          Player.human(id: 'h', name: 'H').copyWith(
            hand: [
              Card.fromRankAndSuit(2, GameConstants.hearts),
              Card.fromRankAndSuit(1, GameConstants.diamonds),
            ],
          ),
        ],
        currentPlayerIndex: 0,
        tableCards: [
          Card.fromRankAndSuit(3, GameConstants.hearts),
          Card.fromRankAndSuit(2, GameConstants.diamonds),
          Card.fromRankAndSuit(4, GameConstants.clubs),
        ],
        deck: Deck.createFullDeck().sublist(10),
        captureHistory: const [],
        targetScore: 21,
        roundNumber: 1,
        startTime: now,
        lastActionTime: now,
      );

      final easyAi = AIPlayer(
        difficulty: GameConstants.aiEasy,
        random: Random(1),
        modelRunner: easyRunner,
      );
      final medAi = AIPlayer(
        difficulty: GameConstants.aiMedium,
        random: Random(1),
        modelRunner: medRunner,
      );
      final hardAi = AIPlayer(
        difficulty: GameConstants.aiHard,
        random: Random(1),
        modelRunner: hardRunner,
      );

      await easyAi.selectMoveAsync(state);
      await medAi.selectMoveAsync(state);
      await hardAi.selectMoveAsync(state);

      expect(easyRunner.batchCalls, 0);
      expect(medRunner.batchCalls, 1);
      expect(hardRunner.batchCalls,
          2); // 1 prior batch + 1 batched opponent-reply search

      await easyAi.dispose();
      await medAi.dispose();
      await hardAi.dispose();
    });

    test(
        '80-game stress test across all difficulty levels yields 0 illegal moves or StateErrors',
        () async {
      final goldenFile =
          File('test/features/ai/fixtures/golden_vectors_v1.json');
      final goldenJson =
          jsonDecode(goldenFile.readAsStringSync()) as Map<String, dynamic>;

      final diffs = [
        GameConstants.aiEasy,
        GameConstants.aiMedium,
        GameConstants.aiHard,
        GameConstants.aiExpert,
      ];

      for (var gameIdx = 0; gameIdx < 80; gameIdx++) {
        final d0 = diffs[gameIdx % diffs.length];
        final d1 = diffs[(gameIdx + 1) % diffs.length];

        final deck = Deck.createFullDeck();
        final rng = Random(1000 + gameIdx);
        deck.shuffle(rng);

        final p0 = Player.ai(id: 'ai_0', name: 'AI0', aiDifficulty: d0)
            .setCurrentTurn(true);
        final p1 = Player.ai(id: 'ai_1', name: 'AI1', aiDifficulty: d1);
        final now = DateTime(2026);

        var state = GameState(
          gameId: 'stress_$gameIdx',
          phase: GamePhase.setup,
          players: [p0, p1],
          currentPlayerIndex: 0,
          tableCards: const [],
          deck: deck,
          captureHistory: const [],
          targetScore: 21,
          roundNumber: 1,
          startTime: now,
          lastActionTime: now,
        ).dealInitialCards();

        final r0 = _GoldenReplayMockRunner.fromFixture(goldenJson);
        final r1 = _GoldenReplayMockRunner.fromFixture(goldenJson);
        final ai0 = AIPlayer(
            difficulty: d0, random: Random(2000 + gameIdx), modelRunner: r0);
        final ai1 = AIPlayer(
            difficulty: d1, random: Random(3000 + gameIdx), modelRunner: r1);
        await ai0.initializeModel();
        await ai1.initializeModel();

        var turns = 0;
        while (state.isPlaying) {
          final activeAi = state.currentPlayerIndex == 0 ? ai0 : ai1;
          final mv = await activeAi.selectMoveAsync(state);
          state = playCard.execute(
            gameState: state,
            playedCard: mv.card,
            selectedCards: mv.captureCards,
          );
          turns++;
        }

        expect(turns, 36);
        expect(state.phase, anyOf(GamePhase.roundEnd, GamePhase.gameEnd));
        await ai0.dispose();
        await ai1.dispose();
      }
    });
  });
}
