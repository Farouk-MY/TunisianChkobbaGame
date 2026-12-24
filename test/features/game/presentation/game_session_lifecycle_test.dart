import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chkobba_tn/core/constants/game_constants.dart';
import 'package:chkobba_tn/core/services/audio_service.dart';
import 'package:chkobba_tn/features/ai/ai_engine/chkobba_model_runner.dart';
import 'package:chkobba_tn/features/game/domain/usecases/calculate_score_usecase.dart';
import 'package:chkobba_tn/features/game/domain/usecases/initialize_game_usecase.dart';
import 'package:chkobba_tn/features/game/domain/usecases/play_card_usecase.dart';
import 'package:chkobba_tn/features/game/domain/usecases/validate_capture_usecase.dart';
import 'package:chkobba_tn/features/game/presentation/providers/game_provider.dart';

class _TestAudioPlayerAdapter implements AudioPlayerAdapter {
  final List<String> playedAssets = <String>[];
  final List<String> calls = <String>[];

  @override
  Future<void> dispose() async => calls.add('dispose');

  @override
  Future<void> pause() async => calls.add('pause');

  @override
  Future<void> playAsset(String assetPath) async {
    calls.add('play:$assetPath');
    playedAssets.add(assetPath);
  }

  @override
  Future<void> resume() async => calls.add('resume');

  @override
  Future<void> setAudioContext(AudioContext context) async =>
      calls.add('setAudioContext');

  @override
  Future<void> setReleaseMode(ReleaseMode mode) async =>
      calls.add('setReleaseMode:${mode.name}');

  @override
  Future<void> setVolume(double volume) async => calls.add('setVolume');

  @override
  Future<void> stop() async => calls.add('stop');
}

class _ControllableModelRunner implements ChkobbaModelRunner {
  bool _loaded = false;
  int scoreCalls = 0;
  int disposeCalls = 0;
  Completer<List<double>>? pendingCompleter;

  @override
  bool get isLoaded => _loaded;

  @override
  String get runtimeBackend => 'controllable_mock';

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
    scoreCalls++;
    final completer = pendingCompleter;
    if (completer != null) {
      pendingCompleter = null;
      return completer.future;
    }
    return List<double>.generate(featureBatch.length, (i) => 1.0 - (i * 0.01));
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
    _loaded = false;
  }
}

GameProvider _buildProvider({
  required AudioService audio,
  required List<_ControllableModelRunner> runners,
  DateTime Function()? nowProvider,
  Duration aiTurnDelay = const Duration(milliseconds: 80),
  Duration aiMinPacingDelay = Duration.zero,
}) {
  final validateCapture = ValidateCaptureUseCase();
  final calculateScore = CalculateScoreUseCase();
  return GameProvider(
    initializeGameUseCase: InitializeGameUseCase(),
    playCardUseCase: PlayCardUseCase(
      validateCaptureUseCase: validateCapture,
      calculateScoreUseCase: calculateScore,
    ),
    validateCaptureUseCase: validateCapture,
    modelRunnerFactory: () {
      final runner = _ControllableModelRunner();
      runners.add(runner);
      return runner;
    },
    audioService: audio,
    nowProvider: nowProvider,
    aiTurnDelay: aiTurnDelay,
    aiMinPacingDelay: aiMinPacingDelay,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('GameProvider session lifecycle, anti-resurrection & timer controls',
      () {
    test(
        'dealing gate locks human play, AI turns, and countdown until completeDealing()',
        () async {
      final music = _TestAudioPlayerAdapter();
      final sfx = List.generate(3, (_) => _TestAudioPlayerAdapter());
      final audio =
          AudioService.forTesting(musicPlayer: music, sfxPlayers: sfx);
      await audio.initialize();
      await audio.enterGame();

      var fakeNow = DateTime(2026, 1, 1, 12, 0, 0);
      final runners = <_ControllableModelRunner>[];
      final provider = _buildProvider(
        audio: audio,
        runners: runners,
        nowProvider: () => fakeNow,
      );

      await provider.startQuickGameVsAI(
        playerName: 'Farouk',
        aiDifficulty: GameConstants.aiMedium,
        turnTimeoutSeconds: 45,
        waitForDealing: true,
        autoScheduleAITurn: true,
      );

      expect(provider.isDealing, isTrue);
      expect(provider.isTimerRunning, isFalse);
      expect(provider.remainingSeconds, 45);

      // Human play blocked while still dealing
      final handCard = provider.gameState!.players[0].hand.first;
      final blockedResult = await provider.playCard(handCard);
      expect(blockedResult, isFalse);
      expect(provider.gameState!.players[0].hand.length, 3);

      // Exit during dealing leaves session terminated and late completeDealing() is ignored
      await provider.endGameSession(reason: GameSessionEndReason.exit);
      expect(provider.isSessionActive, isFalse);
      expect(provider.sessionPhase, GameSessionPhase.terminated);
      expect(audio.currentScene, AudioScene.lobby);

      provider.completeDealing();
      expect(provider.isSessionActive, isFalse);
      expect(provider.gameState, isNull);

      provider.dispose();
      audio.dispose();
    });

    test(
        'exit while AI LiteRT inference is pending prevents stale move, timer, or SFX from resurrecting game',
        () async {
      final music = _TestAudioPlayerAdapter();
      final sfx = List.generate(3, (_) => _TestAudioPlayerAdapter());
      final audio =
          AudioService.forTesting(musicPlayer: music, sfxPlayers: sfx);
      await audio.initialize();
      await audio.enterGame();

      final runners = <_ControllableModelRunner>[];
      final provider = _buildProvider(
        audio: audio,
        runners: runners,
        aiTurnDelay: Duration.zero,
      );

      await provider.startQuickGameVsAI(
        playerName: 'Farouk',
        aiDifficulty: GameConstants.aiMedium,
        turnTimeoutSeconds: 30,
        waitForDealing: false,
        autoScheduleAITurn: true,
      );

      // Human makes a legal move so AI starts thinking
      final validate = ValidateCaptureUseCase();
      final state0 = provider.gameState!;
      final card0 = state0.players[0].hand.first;
      final captures0 = validate.getBestCapture(
        playedCard: card0,
        tableCards: state0.tableCards,
      );

      // Arm a pending completer inside Medium LiteRT inference BEFORE AI executes
      final inferenceCompleter = Completer<List<double>>();
      runners.single.pendingCompleter = inferenceCompleter;

      final played = await provider.playCard(
        card0,
        overrideSelectedCards: captures0,
        triggerAiTurn: true,
      );
      expect(played, isTrue);

      // Allow the zero-duration AI schedule timer to fire and enter scoreCandidates()
      await Future<void>.delayed(const Duration(milliseconds: 25));
      expect(runners.single.scoreCalls, 1);

      // Flush SFX from human card placement, then simulate player exiting cleanly via Back button
      await audio.flushSfxQueueForTesting();
      final sfxPlaysBeforeExit =
          sfx.fold<int>(0, (sum, p) => sum + p.playedAssets.length);

      await provider.endGameSession(reason: GameSessionEndReason.backButton);
      expect(provider.isSessionActive, isFalse);
      expect(audio.currentScene, AudioScene.lobby);
      expect(runners.single.disposeCalls, 1);

      // Now late LiteRT inference returns asynchronously after exit!
      inferenceCompleter.complete(const [0.95, 0.42, 0.10, 0.05]);
      await Future<void>.delayed(const Duration(milliseconds: 30));
      await audio.flushSfxQueueForTesting();

      // Must NOT resurrect session, start timers, notify stale state, or play game SFX
      expect(provider.isSessionActive, isFalse);
      expect(provider.gameState, isNull);
      expect(provider.isTimerRunning, isFalse);
      expect(audio.currentScene, AudioScene.lobby);
      final sfxPlaysAfterLateAi =
          sfx.fold<int>(0, (sum, p) => sum + p.playedAssets.length);
      expect(sfxPlaysAfterLateAi, sfxPlaysBeforeExit);

      // Repeated exit calls are idempotent and safe
      await provider.endGameSession(reason: GameSessionEndReason.exit);
      await provider.endGameSession(reason: GameSessionEndReason.routePop);
      expect(provider.isSessionActive, isFalse);

      provider.dispose();
      audio.dispose();
    });

    test(
        'wall-clock timer counts down, pauses on overlay/lifecycle, and executes mandatory capture on timeout',
        () async {
      final music = _TestAudioPlayerAdapter();
      final sfx = List.generate(3, (_) => _TestAudioPlayerAdapter());
      final audio =
          AudioService.forTesting(musicPlayer: music, sfxPlayers: sfx);
      await audio.initialize();
      await audio.enterGame();

      var fakeNow = DateTime(2026, 1, 1, 12, 0, 0);
      final runners = <_ControllableModelRunner>[];
      final provider = _buildProvider(
        audio: audio,
        runners: runners,
        nowProvider: () => fakeNow,
      );

      await provider.startQuickGameVsAI(
        playerName: 'Farouk',
        aiDifficulty: GameConstants.aiEasy,
        turnTimeoutSeconds: 30,
        waitForDealing: true,
        autoScheduleAITurn: false,
      );
      expect(provider.isTimerRunning, isFalse);

      provider.completeDealing();
      expect(provider.isTimerRunning, isTrue);
      expect(provider.remainingSeconds, 30);

      // Advance clock by 5 seconds -> 25s left
      fakeNow = fakeNow.add(const Duration(seconds: 5));
      provider.evaluateTimerTick();
      expect(provider.remainingSeconds, 25);

      // Pause during overlay / app background -> time elapsing must not drain timer
      provider.handleAppLifecycleState(AppLifecycleState.paused);
      expect(provider.isTimerPaused, isTrue);
      fakeNow = fakeNow.add(const Duration(seconds: 15));
      provider.evaluateTimerTick();
      expect(provider.remainingSeconds, 25);

      // Resume -> still has ~25s remaining
      provider.handleAppLifecycleState(AppLifecycleState.resumed);
      expect(provider.isTimerPaused, isFalse);
      provider.evaluateTimerTick();
      expect(provider.remainingSeconds, 25);

      // Let remaining 25s expire -> triggers legal timeout auto-play
      final sessionBeforeTimeout = provider.activeSessionId;
      fakeNow = fakeNow.add(const Duration(seconds: 26));
      provider.evaluateTimerTick();
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(provider.activeSessionId, sessionBeforeTimeout);
      expect(provider.gameState!.players[0].hand.length, 2);
      expect(provider.lastTurnOutcome?.isTimeoutAutoPlay, isTrue);
      expect(provider.gameState!.isAITurn, isTrue);

      provider.dispose();
      audio.dispose();
    });

    test(
        'turnTimeoutSeconds == 0 disables countdown completely and playAgain isolates old delayed AI',
        () async {
      final music = _TestAudioPlayerAdapter();
      final sfx = List.generate(3, (_) => _TestAudioPlayerAdapter());
      final audio =
          AudioService.forTesting(musicPlayer: music, sfxPlayers: sfx);
      await audio.initialize();
      await audio.enterGame();

      var fakeNow = DateTime(2026, 1, 1, 12, 0, 0);
      final runners = <_ControllableModelRunner>[];
      final provider = _buildProvider(
        audio: audio,
        runners: runners,
        nowProvider: () => fakeNow,
        aiTurnDelay: Duration.zero,
      );

      await provider.startQuickGameVsAI(
        playerName: 'Farouk',
        aiDifficulty: GameConstants.aiMedium,
        turnTimeoutSeconds: 0,
        waitForDealing: false,
        autoScheduleAITurn: true,
      );

      expect(provider.isTimerEnabled, isFalse);
      expect(provider.isTimerRunning, isFalse);
      fakeNow = fakeNow.add(const Duration(minutes: 5));
      provider.evaluateTimerTick();
      expect(provider.gameState!.players[0].hand.length, 3);

      // Put Session 1 AI in flight
      final validate = ValidateCaptureUseCase();
      final card0 = provider.gameState!.players[0].hand.first;
      final captures0 = validate.getBestCapture(
        playedCard: card0,
        tableCards: provider.gameState!.tableCards,
      );
      final session1Completer = Completer<List<double>>();
      runners[0].pendingCompleter = session1Completer;
      await provider.playCard(
        card0,
        overrideSelectedCards: captures0,
        triggerAiTurn: true,
      );
      await Future<void>.delayed(const Duration(milliseconds: 25));

      final session1Id = provider.activeSessionId;

      // Restart into Session 2 before Session 1 finishes
      await provider.playAgain(
          waitForDealing: false, autoScheduleAITurn: false);
      final session2Id = provider.activeSessionId;
      expect(session2Id, isNot(session1Id));
      expect(provider.gameState!.players[0].hand.length, 3);
      expect(provider.gameState!.isHumanTurn, isTrue);

      // Late completion from Session 1 must not alter Session 2!
      session1Completer.complete(const [0.99, 0.50, 0.10]);
      await Future<void>.delayed(const Duration(milliseconds: 25));

      expect(provider.activeSessionId, session2Id);
      expect(provider.gameState!.players[0].hand.length, 3);
      expect(provider.gameState!.isHumanTurn, isTrue);

      provider.dispose();
      audio.dispose();
    });
  });
}
