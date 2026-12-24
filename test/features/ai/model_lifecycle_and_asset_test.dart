import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:chkobba_tn/core/constants/game_constants.dart';
import 'package:chkobba_tn/features/ai/ai_engine/ai_player.dart';
import 'package:chkobba_tn/features/ai/ai_engine/chkobba_feature_encoder.dart';
import 'package:chkobba_tn/features/ai/ai_engine/chkobba_model_runner.dart';
import 'package:chkobba_tn/features/game/domain/entities/card.dart';
import 'package:chkobba_tn/features/game/domain/entities/game_state.dart';
import 'package:chkobba_tn/features/game/domain/entities/player.dart';

class _RecordingMockRunner implements ChkobbaModelRunner {
  bool shouldFailInit;
  bool returnNonFinite = false;
  int initCalls = 0;
  int inferenceCalls = 0;
  int disposeCalls = 0;
  List<int> recordedFeatureLengths = [];
  bool _loaded = false;
  String? _error;

  _RecordingMockRunner({
    this.shouldFailInit = false,
  });

  @override
  bool get isLoaded => _loaded;

  @override
  String get runtimeBackend => _loaded ? 'mock_litert' : 'mock_unloaded';

  @override
  String? get loadError => _error;

  @override
  Future<void> initialize({
    String assetPath = ChkobbaModelRunner.defaultModelAssetPath,
  }) async {
    initCalls++;
    if (shouldFailInit) {
      _loaded = false;
      _error = 'Simulated invalid model asset';
      return;
    }
    _loaded = true;
    _error = null;
  }

  @override
  Future<List<double>> scoreCandidates(List<Float32List> featureBatch) async {
    if (!_loaded) throw StateError('Not loaded');
    inferenceCalls++;
    for (final vec in featureBatch) {
      recordedFeatureLengths.add(vec.length);
    }
    if (returnNonFinite) {
      return List<double>.filled(featureBatch.length, double.nan);
    }
    // Prefer higher card-capture gain index 150 consistently for deterministic tests
    return [
      for (final vec in featureBatch)
        vec[149] * 5.0 + vec[154] * 3.0 + vec[150],
    ];
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
    _loaded = false;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Model asset integrity and lifecycle management', () {
    test('bundled TFLite asset exists and passes TFL3 FlatBuffer verification',
        () async {
      final result = await TfliteAssetVerifier.loadAndVerifyAsset(
        ChkobbaModelRunner.defaultModelAssetPath,
      );

      expect(result.verification.isValid, isTrue,
          reason: result.verification.error);
      expect(result.verification.fileIdentifier, 'TFL3');
      expect(result.verification.byteLength, greaterThan(10000));
      expect(result.verification.byteLength, lessThan(500000));
    });

    test('invalid or corrupt model bytes fail verification gracefully',
        () async {
      final tooSmall =
          TfliteAssetVerifier.verifyBytes(Uint8List.fromList([1, 2, 3]));
      expect(tooSmall.isValid, isFalse);

      final badMagic = Uint8List(128)..setRange(4, 8, 'JUNK'.codeUnits);
      final badHeader = TfliteAssetVerifier.verifyBytes(badMagic);
      expect(badHeader.isValid, isFalse);

      final missingAsset = await TfliteAssetVerifier.loadAndVerifyAsset(
        'assets/models/does_not_exist.tflite',
      );
      expect(missingAsset.verification.isValid, isFalse);
      expect(missingAsset.bytes, isNull);
    });

    test(
        'AIPlayer loads model once, validates feature dimensions, falls back on NaN, and disposes cleanly',
        () async {
      final runner = _RecordingMockRunner();
      final ai = AIPlayer(
        difficulty: GameConstants.aiMedium,
        modelRunner: runner,
      );

      final hand = [
        Card.fromRankAndSuit(7, GameConstants.hearts),
        Card.fromRankAndSuit(3, GameConstants.clubs),
      ];
      final table = [
        Card.fromRankAndSuit(7, GameConstants.diamonds),
        Card.fromRankAndSuit(2, GameConstants.spades),
      ];
      final now = DateTime(2026);
      final state = GameState(
        gameId: 'lifecycle_test',
        phase: GamePhase.playing,
        players: [
          Player.ai(id: 'ai', aiDifficulty: GameConstants.aiMedium)
              .copyWith(hand: hand, isCurrentTurn: true),
          Player.human(id: 'h', name: 'H').copyWith(
            hand: [Card.fromRankAndSuit(1, GameConstants.spades)],
          ),
        ],
        currentPlayerIndex: 0,
        tableCards: table,
        deck: const [],
        captureHistory: const [],
        targetScore: 21,
        roundNumber: 1,
        startTime: now,
        lastActionTime: now,
      );

      await ai.initializeModel();
      final m1 = await ai.selectMoveAsync(state);
      final m2 = await ai.selectMoveAsync(state);

      // Model initialized exactly once across multiple turns
      expect(runner.initCalls, 1);
      expect(runner.inferenceCalls, 2);
      expect(
        runner.recordedFeatureLengths,
        everyElement(ChkobbaFeatureEncoder.featureDim),
      );
      expect(m1.card, m2.card);
      expect(m1.captureCards, m2.captureCards);

      // Corrupt/NaN inference scores safely fall back to legal tactical move
      runner.returnNonFinite = true;
      final fallbackMove = await ai.selectMoveAsync(state);
      expect(fallbackMove.isCapture, isTrue);

      await ai.dispose();
      expect(runner.disposeCalls, 1);
      expect(() => ai.selectMoveAsync(state), throwsStateError);
    });

    test('failed model init degrades gracefully to legal tactical fallback',
        () async {
      final runner = _RecordingMockRunner(shouldFailInit: true);
      final ai = AIPlayer(
        difficulty: GameConstants.aiMedium,
        modelRunner: runner,
      );

      await ai.initializeModel();
      expect(ai.isModelLoaded, isFalse);

      final now = DateTime(2026);
      final state = GameState(
        gameId: 'fallback_test',
        phase: GamePhase.playing,
        players: [
          Player.ai(id: 'ai', aiDifficulty: GameConstants.aiMedium).copyWith(
            hand: [
              Card.fromRankAndSuit(5, GameConstants.hearts),
              Card.fromRankAndSuit(2, GameConstants.clubs),
            ],
            isCurrentTurn: true,
          ),
          Player.human(id: 'h', name: 'H'),
        ],
        currentPlayerIndex: 0,
        tableCards: [Card.fromRankAndSuit(5, GameConstants.spades)],
        deck: const [],
        captureHistory: const [],
        targetScore: 21,
        roundNumber: 1,
        startTime: now,
        lastActionTime: now,
      );

      final move = await ai.selectMoveAsync(state);
      expect(move.card, Card.fromRankAndSuit(5, GameConstants.hearts));
      expect(
          move.captureCards, [Card.fromRankAndSuit(5, GameConstants.spades)]);
    });
  });
}
