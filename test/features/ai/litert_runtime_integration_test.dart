import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_litert/flutter_litert.dart' show TensorType;
import 'package:flutter_test/flutter_test.dart';
import 'package:chkobba_tn/core/constants/game_constants.dart';
import 'package:chkobba_tn/features/ai/ai_engine/ai_player.dart';
import 'package:chkobba_tn/features/ai/ai_engine/chkobba_feature_encoder.dart';
import 'package:chkobba_tn/features/ai/ai_engine/chkobba_model_runner.dart';
import 'package:chkobba_tn/features/ai/ai_engine/litert_model_runner.dart';
import 'package:chkobba_tn/features/game/domain/entities/card.dart';
import 'package:chkobba_tn/features/game/domain/entities/game_state.dart';
import 'package:chkobba_tn/features/game/domain/entities/player.dart';
import 'package:chkobba_tn/features/game/domain/usecases/calculate_score_usecase.dart';
import 'package:chkobba_tn/features/game/domain/usecases/initialize_game_usecase.dart';
import 'package:chkobba_tn/features/game/domain/usecases/play_card_usecase.dart';
import 'package:chkobba_tn/features/game/domain/usecases/validate_capture_usecase.dart';
import 'package:chkobba_tn/features/game/presentation/providers/game_provider.dart';

class _InMemoryAssetBundle extends CachingAssetBundle {
  final Map<String, Uint8List> _assets;

  _InMemoryAssetBundle(this._assets);

  @override
  Future<ByteData> load(String key) async {
    final bytes = _assets[key];
    if (bytes == null) {
      throw FlutterError('Unable to load asset: "$key".');
    }
    return ByteData.sublistView(bytes);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Real flutter_litert runtime integration', () {
    test(
      'LiteRtModelRunner loads bundled chkobba_ai_v1.tflite, validates [1,160]->[1,1] float32, and matches golden TFLite scores',
      () async {
        final runner = LiteRtModelRunner(
          numThreads: 2,
          useXnnpack: true,
        );

        // Concurrent init calls must share the single load lifecycle cleanly.
        await Future.wait([
          runner.initialize(),
          runner.initialize(),
        ]);

        expect(runner.isLoaded, isTrue, reason: runner.loadError);
        expect(runner.loadError, isNull);
        expect(
          runner.runtimeBackend,
          anyOf('litert_xnnpack', 'litert_cpu'),
        );
        expect(runner.inputShape, [1, ChkobbaFeatureEncoder.featureDim]);
        expect(runner.outputShape, [1, 1]);
        expect(runner.inputType, TensorType.float32);
        expect(runner.outputType, TensorType.float32);
        expect(runner.lastLoadDurationMicroseconds, isNotNull);

        final fixtureFile = File(
          'test/features/ai/fixtures/golden_vectors_v1.json',
        );
        final payload =
            jsonDecode(fixtureFile.readAsStringSync()) as Map<String, dynamic>;
        final cases = payload['cases'] as List<dynamic>;

        final batch = <Float32List>[];
        final expectedScores = <double>[];
        for (final rawCase in cases) {
          final c = rawCase as Map<String, dynamic>;
          for (final rawCand in c['candidates'] as List<dynamic>) {
            final cand = rawCand as Map<String, dynamic>;
            final feats = Float32List.fromList([
              for (final v in cand['features'] as List<dynamic>)
                (v as num).toDouble(),
            ]);
            batch.add(feats);
            expectedScores.add((cand['tflite_score'] as num).toDouble());
          }
        }

        final scoresRun1 = await runner.scoreCandidates(batch);
        final scoresRun2 = await runner.scoreCandidates(batch);

        expect(scoresRun1.length, expectedScores.length);
        expect(scoresRun2, orderedEquals(scoresRun1));
        expect(runner.lastInferenceDurationMicroseconds, isNotNull);

        for (var i = 0; i < expectedScores.length; i++) {
          expect(scoresRun1[i].isFinite, isTrue);
          expect(
            (scoresRun1[i] - expectedScores[i]).abs(),
            lessThan(1e-3),
            reason: 'Golden score divergence at candidate $i',
          );
        }

        // Empty batch is a safe no-op.
        expect(await runner.scoreCandidates(const []), isEmpty);

        // Malformed feature vector width throws ArgumentError instead of native crash.
        expect(
          () => runner.scoreCandidates([Float32List(10)]),
          throwsArgumentError,
        );

        await runner.dispose();
        await runner.dispose(); // idempotent
        expect(runner.isLoaded, isFalse);
        expect(runner.runtimeBackend, 'disposed');
        expect(
          () => runner.scoreCandidates([batch.first]),
          throwsStateError,
        );
      },
    );

    test(
      'LiteRtModelRunner CPU-only configuration executes finite inference cleanly',
      () async {
        final runner = LiteRtModelRunner(
          numThreads: 1,
          useXnnpack: false,
        );
        await runner.initialize();

        expect(runner.isLoaded, isTrue, reason: runner.loadError);
        expect(runner.runtimeBackend, 'litert_cpu');

        final probe = Float32List(ChkobbaFeatureEncoder.featureDim);
        final out = await runner.scoreCandidates([probe]);
        expect(out.length, 1);
        expect(out.first.isFinite, isTrue);

        await runner.dispose();
      },
    );

    test(
      'LiteRtModelRunner degrades honestly to fallback_tactical on missing or corrupt assets',
      () async {
        final corruptBytes = Uint8List(128)..setRange(4, 8, 'JUNK'.codeUnits);
        final badRunner = LiteRtModelRunner(
          assetBundle: _InMemoryAssetBundle({
            ChkobbaModelRunner.defaultModelAssetPath: corruptBytes,
          }),
        );

        await badRunner.initialize();
        expect(badRunner.isLoaded, isFalse);
        expect(badRunner.runtimeBackend, 'fallback_tactical');
        expect(badRunner.loadError, isNotNull);

        // AIPlayer must complete init safely and still pick legal moves.
        final ai = AIPlayer(
          difficulty: GameConstants.aiMedium,
          modelRunner: badRunner,
        );
        await ai.initializeModel();
        expect(ai.isModelLoaded, isFalse);
        expect(ai.activeBackend, 'fallback_tactical');

        final now = DateTime(2026);
        final state = GameState(
          gameId: 'corrupt_fallback',
          phase: GamePhase.playing,
          players: [
            Player.ai(id: 'ai', aiDifficulty: GameConstants.aiMedium).copyWith(
              hand: [
                Card.fromRankAndSuit(7, GameConstants.diamonds),
                Card.fromRankAndSuit(2, GameConstants.clubs),
              ],
              isCurrentTurn: true,
            ),
            Player.human(id: 'h', name: 'H'),
          ],
          currentPlayerIndex: 0,
          tableCards: [Card.fromRankAndSuit(7, GameConstants.hearts)],
          deck: const [],
          captureHistory: const [],
          targetScore: 21,
          roundNumber: 1,
          startTime: now,
          lastActionTime: now,
        );

        final move = await ai.selectMoveAsync(state);
        expect(move.card, Card.fromRankAndSuit(7, GameConstants.diamonds));
        expect(
            move.captureCards, [Card.fromRankAndSuit(7, GameConstants.hearts)]);

        await ai.dispose();
      },
    );

    test(
      'GameProvider wires LiteRtModelRunner across Easy/Medium/Hard without reloading per turn',
      () async {
        final validateCapture = ValidateCaptureUseCase();
        final calculateScore = CalculateScoreUseCase();
        final playCard = PlayCardUseCase(
          validateCaptureUseCase: validateCapture,
          calculateScoreUseCase: calculateScore,
        );

        final provider = GameProvider(
          initializeGameUseCase: InitializeGameUseCase(),
          playCardUseCase: playCard,
          validateCaptureUseCase: validateCapture,
          modelRunnerFactory: () => LiteRtModelRunner(),
        );

        // Easy keeps heuristic path without activating neural inference.
        await provider.startQuickGameVsAI(
          playerName: 'Amina',
          aiDifficulty: GameConstants.aiEasy,
        );
        expect(provider.isAiModelLoaded, isFalse);
        expect(provider.aiActiveBackend, 'easy_heuristic');

        // Medium loads real LiteRT once at match start and plays legal AI turns.
        await provider.startQuickGameVsAI(
          playerName: 'Amina',
          aiDifficulty: GameConstants.aiMedium,
        );
        expect(provider.isAiModelLoaded, isTrue,
            reason: provider.aiModelLoadError);
        expect(
          provider.aiActiveBackend,
          anyOf('litert_xnnpack', 'litert_cpu'),
        );

        // Play human turn then AI turn cleanly.
        final humanCard = provider.gameState!.currentPlayer.hand.first;
        await provider.playCard(humanCard);
        expect(provider.gameState!.isAITurn, isTrue);

        await provider.playAITurn();
        expect(provider.errorMessage, isNull);
        expect(provider.gameState!.isHumanTurn, isTrue);
        expect(provider.isAiModelLoaded, isTrue);

        provider.dispose();
      },
    );
  });
}
