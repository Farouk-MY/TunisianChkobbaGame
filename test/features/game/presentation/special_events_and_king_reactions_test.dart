import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chkobba_tn/core/constants/game_constants.dart';
import 'package:chkobba_tn/core/localization/app_localization_config.dart';
import 'package:chkobba_tn/core/services/audio_service.dart';
import 'package:chkobba_tn/core/services/mp3_duration_reader.dart';
import 'package:chkobba_tn/core/theme/theme_provider.dart';
import 'package:chkobba_tn/features/ai/ai_engine/ai_personality.dart';
import 'package:chkobba_tn/features/game/domain/entities/card.dart' as game_card;
import 'package:chkobba_tn/features/game/domain/entities/game_state.dart';
import 'package:chkobba_tn/features/game/domain/entities/player.dart';
import 'package:chkobba_tn/features/game/domain/usecases/calculate_score_usecase.dart';
import 'package:chkobba_tn/features/game/domain/usecases/initialize_game_usecase.dart';
import 'package:chkobba_tn/features/game/domain/usecases/play_card_usecase.dart';
import 'package:chkobba_tn/features/game/domain/usecases/validate_capture_usecase.dart';
import 'package:chkobba_tn/features/game/presentation/celebrations/special_event_controllers.dart';
import 'package:chkobba_tn/features/game/presentation/pages/game_board_page.dart';
import 'package:chkobba_tn/features/game/presentation/providers/game_provider.dart';
import 'package:chkobba_tn/features/game/presentation/widgets/chkobba_celebration_animation.dart';
import 'package:chkobba_tn/features/game/presentation/widgets/hayya_snake_animation.dart';
import 'package:chkobba_tn/features/reactions/domain/ai_reaction_policy.dart';
import 'package:chkobba_tn/features/reactions/domain/reaction_models.dart';
import 'package:chkobba_tn/features/reactions/presentation/widgets/reaction_video_player.dart';

class _SilentAdapter implements AudioPlayerAdapter {
  @override
  Future<void> dispose() async {}
  @override
  Future<void> pause() async {}
  @override
  Future<void> playAsset(String assetPath) async {}
  @override
  Future<void> resume() async {}
  @override
  Future<void> setAudioContext(AudioContext context) async {}
  @override
  Future<void> setReleaseMode(ReleaseMode mode) async {}
  @override
  Future<void> setVolume(double volume) async {}
  @override
  Future<void> stop() async {}
}

class _InstrumentedVoiceAdapter implements VoiceAudioPlayerAdapter {
  final List<String> playedAssets = [];
  int activePlays = 0;
  int maxConcurrentPlays = 0;
  int stopCalls = 0;

  final StreamController<Duration> _posCtrl =
      StreamController<Duration>.broadcast();
  final StreamController<void> _completeCtrl =
      StreamController<void>.broadcast();

  void emitPosition(Duration d) {
    if (!_posCtrl.isClosed) _posCtrl.add(d);
  }

  void emitComplete() {
    if (activePlays > 0) activePlays--;
    if (!_completeCtrl.isClosed) _completeCtrl.add(null);
  }

  @override
  Future<void> setReleaseMode(ReleaseMode mode) async {}

  @override
  Future<void> setAudioContext(AudioContext context) async {}

  @override
  Future<Duration?> preloadAsset(String assetPath) async {
    return Mp3DurationReader.readDurationFromFile('assets/$assetPath');
  }

  @override
  Future<void> playVoiceAsset(String assetPath, {required double volume}) async {
    playedAssets.add(assetPath);
    activePlays++;
    if (activePlays > maxConcurrentPlays) {
      maxConcurrentPlays = activePlays;
    }
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    activePlays = 0;
  }

  @override
  Future<void> dispose() async {
    await _posCtrl.close();
    await _completeCtrl.close();
  }

  @override
  Stream<Duration> get onPositionChanged => _posCtrl.stream;

  @override
  Stream<void> get onComplete => _completeCtrl.stream;
}

class _FakeVideoGateway implements ReactionVideoGateway {
  int _nextId = 100;
  final List<String> createdAssets = [];
  final List<int> replayedTextureIds = [];
  final List<int> disposedTextureIds = [];
  final Map<int, VoidCallback> _onCompleted = {};

  void finishTexture(int textureId) {
    _onCompleted[textureId]?.call();
  }

  @override
  Future<ReactionVideoHandle?> create({
    required String assetPath,
    required double volume,
  }) async {
    createdAssets.add(assetPath);
    final id = _nextId++;
    return ReactionVideoHandle(
      textureId: id,
      width: 1280,
      height: 720,
      durationMs: 10000,
    );
  }

  @override
  Future<Uint8List?> getThumbnail({
    required String assetPath,
    int timeUs = 1200000,
  }) async =>
      null;

  @override
  Future<bool> replay(int textureId) async {
    replayedTextureIds.add(textureId);
    return true;
  }

  @override
  Future<void> setVolume(int textureId, double volume) async {}

  @override
  Future<void> disposeTexture(int textureId) async {
    disposedTextureIds.add(textureId);
    _onCompleted.remove(textureId);
  }

  @override
  void registerCallbacks(
    int textureId, {
    required VoidCallback onCompleted,
    VoidCallback? onError,
  }) {
    _onCompleted[textureId] = onCompleted;
  }

  @override
  void unregisterCallbacks(int textureId) {
    _onCompleted.remove(textureId);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Real ElevenLabs Voice Durations & Speaker Mappings', () {
    test('all 4 ElevenLabs recordings exist and Mp3DurationReader reads exact durations',
        () {
      const expected = {
        'assets/audio/chkoba_man.mp3': 1567,
        'assets/audio/chkoba_women.mp3': 2116,
        'assets/audio/Haya_man.mp3': 1567,
        'assets/audio/Haya_women.mp3': 1306,
      };

      for (final entry in expected.entries) {
        final file = File(entry.key);
        expect(file.existsSync(), isTrue, reason: 'Missing ${entry.key}');
        final parsed = Mp3DurationReader.readDurationFromFile(entry.key);
        expect(parsed, isNotNull, reason: 'Failed parsing ${entry.key}');
        expect(
          (parsed!.inMilliseconds - entry.value).abs(),
          lessThanOrEqualTo(35),
          reason:
              'Duration mismatch for ${entry.key}: parsed=${parsed.inMilliseconds}ms vs expected=${entry.value}ms',
        );
      }

      expect(
        AudioService.voiceAssetFor(isChkobba: true, isFemale: false),
        'audio/chkoba_man.mp3',
      );
      expect(
        AudioService.voiceAssetFor(isChkobba: true, isFemale: true),
        'audio/chkoba_women.mp3',
      );
      expect(
        AudioService.voiceAssetFor(isChkobba: false, isFemale: false),
        'audio/Haya_man.mp3',
      );
      expect(
        AudioService.voiceAssetFor(isChkobba: false, isFemale: true),
        'audio/Haya_women.mp3',
      );
    });
  });

  group('Synchronized Chkobba & Hayya Audio-Visual Controllers (King & Queen)', () {
    testWidgets(
      'King & Queen Chkobba/Hayya lock AnimationController.duration 1:1 to exact voice duration, prevent overlap, deduplicate & replay cleanly',
      (tester) async {
        final voice = _InstrumentedVoiceAdapter();
        final audio = AudioService.forTesting(
          musicPlayer: _SilentAdapter(),
          sfxPlayers: [_SilentAdapter()],
          voicePlayer: voice,
        );
        await audio.initialize();
        await audio.enterGame();

        final coordinator = GameplaySpecialEventCoordinator(
          vsync: tester,
          audioService: audio,
          interEventGap: Duration.zero,
        );
        addTearDown(() {
          coordinator.dispose();
          audio.dispose();
        });
        await coordinator.preloadAll();

        final sevenD =
            game_card.Card.fromRankAndSuit(7, GameConstants.diamonds);
        final sevenH = game_card.Card.fromRankAndSuit(7, GameConstants.hearts);

        // 1. King Chkobba -> audio/chkoba_man.mp3 (~1567 ms)
        final acceptedKingChk = coordinator.enqueue(
          SpecialEventPayload(
            eventId: 't1_chkobba',
            kind: SpecialEventKind.chkobba,
            character: MascotCharacter.king,
            isPositiveForLocal: true,
            actorName: 'King',
            playedCard: sevenH,
            capturedCards: [sevenD],
          ),
        );
        expect(acceptedKingChk, isTrue);

        // Duplicate rebuild trigger with same eventId is ignored
        expect(
          coordinator.enqueue(
            const SpecialEventPayload(
              eventId: 't1_chkobba',
              kind: SpecialEventKind.chkobba,
              character: MascotCharacter.king,
              isPositiveForLocal: true,
              actorName: 'King',
            ),
          ),
          isFalse,
        );

        // Simultaneous Queen Hayya enqueued while King Chkobba is active -> must queue sequentially without overlapping audio
        expect(
          coordinator.enqueue(
            SpecialEventPayload(
              eventId: 't1_hayya',
              kind: SpecialEventKind.hayya,
              character: MascotCharacter.queen,
              isPositiveForLocal: false,
              actorName: 'Queen',
              playedCard: sevenH,
              capturedCards: [sevenD],
            ),
          ),
          isTrue,
        );

        await tester.pump(); // resolve preload microtask & start forward()
        await tester.pump(); // record ticker startTime (t = 0.0)
        expect(coordinator.activeEvent?.kind, SpecialEventKind.chkobba);
        expect(coordinator.activeAudioAsset, 'audio/chkoba_man.mp3');
        expect(
          coordinator.chkobbaController.animationController.duration,
          equals(coordinator.activeDuration),
        );
        expect(voice.playedAssets, ['audio/chkoba_man.mp3']);
        expect(voice.maxConcurrentPlays, 1);

        // Advance through King Chkobba full duration + emit audio completion
        final kingChkMs = coordinator.activeDuration!.inMilliseconds;
        await tester.pump(Duration(milliseconds: kingChkMs + 50));
        voice.emitComplete();
        await tester.pump(); // resolve trigger completion & start queued Hayya
        await tester.pump(); // record Hayya ticker startTime (t = 0.0)

        // Now Queen Hayya starts automatically (~1306 ms) with zero overlap
        expect(coordinator.activeEvent?.kind, SpecialEventKind.hayya);
        expect(coordinator.activeAudioAsset, 'audio/Haya_women.mp3');
        expect(
          coordinator.hayyaController.animationController.duration,
          equals(coordinator.activeDuration),
        );
        expect(voice.playedAssets, ['audio/chkoba_man.mp3', 'audio/Haya_women.mp3']);
        expect(voice.maxConcurrentPlays, 1);

        final queenHayyaMs = coordinator.activeDuration!.inMilliseconds;
        await tester.pump(Duration(milliseconds: queenHayyaMs + 50));
        voice.emitComplete();
        await tester.pump();
        await tester.pump();

        expect(coordinator.isPlaying, isFalse);

        // 2. Queen Chkobba (~2116 ms) & King Hayya (~1567 ms) replay cleanly
        coordinator.enqueue(
          const SpecialEventPayload(
            eventId: 't2_queen_chkobba',
            kind: SpecialEventKind.chkobba,
            character: MascotCharacter.queen,
            isPositiveForLocal: true,
            actorName: 'Queen',
          ),
        );
        await tester.pump();
        await tester.pump();
        expect(coordinator.activeAudioAsset, 'audio/chkoba_women.mp3');
        expect(coordinator.activeDuration!.inMilliseconds, greaterThan(2050));
        await tester.pump(
          Duration(milliseconds: coordinator.activeDuration!.inMilliseconds + 50),
        );
        voice.emitComplete();
        await tester.pump();
        await tester.pump();

        coordinator.enqueue(
          const SpecialEventPayload(
            eventId: 't3_king_hayya',
            kind: SpecialEventKind.hayya,
            character: MascotCharacter.king,
            isPositiveForLocal: true,
            actorName: 'King',
          ),
        );
        await tester.pump();
        await tester.pump();
        expect(coordinator.activeAudioAsset, 'audio/Haya_man.mp3');
        expect(coordinator.activeDuration!.inMilliseconds, inInclusiveRange(1500, 1620));

        // Interrupt / exit mid-playback cleans up voice and state cleanly
        await coordinator.cancelAll(stopAudio: true);
        expect(coordinator.isPlaying, isFalse);
        expect(voice.stopCalls, greaterThanOrEqualTo(1));
      },
    );
  });

  group('King Video Reaction Player Lifecycle & Visual Animations', () {
    testWidgets(
      'ReactionVideoPlayer initializes, preserves 16:9 ratio, plays once, replays, and disposes cleanly for all 3 King videos',
      (tester) async {
        final fakeGateway = _FakeVideoGateway();
        ReactionVideoPlayer.debugGatewayOverride = fakeGateway;
        addTearDown(() => ReactionVideoPlayer.debugGatewayOverride = null);

        var completedCount = 0;

        for (final asset in const [
          ReactionCatalog.kingLaughingAsset,
          ReactionCatalog.kingCryingAsset,
          ReactionCatalog.kingAngryAsset,
        ]) {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Center(
                  child: ReactionVideoPlayer(
                    asset: asset,
                    eventKey: 'evt_${asset.reactionId.name}_1',
                    onCompleted: () => completedCount++,
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          expect(fakeGateway.createdAssets.last, asset.assetPath);
          final aspectFinder = find.byType(AspectRatio);
          expect(aspectFinder, findsOneWidget);
          final aspectWidget = tester.widget<AspectRatio>(aspectFinder);
          expect(aspectWidget.aspectRatio, closeTo(16 / 9, 1e-4));

          // Complete playback once
          final currentTex = 99 + fakeGateway.createdAssets.length;
          fakeGateway.finishTexture(currentTex);
          await tester.pump();
        }
        expect(completedCount, 3);

        // Trigger replay with a new eventKey on the same asset
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: ReactionVideoPlayer(
                  asset: ReactionCatalog.kingAngryAsset,
                  eventKey: 'evt_angry_replay_2',
                  onCompleted: () => completedCount++,
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(fakeGateway.replayedTextureIds, isNotEmpty);

        // Unmount -> native texture must be disposed
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(fakeGateway.disposedTextureIds.length, 3);
      },
    );

    testWidgets(
      'ChkobbaCelebrationAnimation and HayyaSnakeAnimation render cleanly across 0.0 -> 1.0 and reducedMotion',
      (tester) async {
        final sevenD =
            game_card.Card.fromRankAndSuit(7, GameConstants.diamonds);
        final sevenH = game_card.Card.fromRankAndSuit(7, GameConstants.hearts);

        for (final reduced in [false, true]) {
          for (final t in [0.0, 0.22, 0.50, 0.85, 1.0]) {
            await tester.pumpWidget(
              MaterialApp(
                home: Scaffold(
                  body: Stack(
                    fit: StackFit.expand,
                    children: [
                      ChkobbaCelebrationAnimation(
                        progress: AlwaysStoppedAnimation(t),
                        reducedMotion: reduced,
                        payload: SpecialEventPayload(
                          eventId: 'render_chk_$t',
                          kind: SpecialEventKind.chkobba,
                          character: MascotCharacter.king,
                          isPositiveForLocal: true,
                          actorName: 'King',
                          playedCard: sevenH,
                          capturedCards: [sevenD],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
            expect(tester.takeException(), isNull);

            await tester.pumpWidget(
              MaterialApp(
                home: Scaffold(
                  body: Stack(
                    fit: StackFit.expand,
                    children: [
                      HayyaSnakeAnimation(
                        progress: AlwaysStoppedAnimation(t),
                        reducedMotion: reduced,
                        payload: SpecialEventPayload(
                          eventId: 'render_hayya_$t',
                          kind: SpecialEventKind.hayya,
                          character: MascotCharacter.queen,
                          isPositiveForLocal: true,
                          actorName: 'Queen',
                          playedCard: sevenH,
                          capturedCards: [sevenD],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
            expect(tester.takeException(), isNull);
          }
        }
      },
    );

    test(
      'AIReactionPolicy maps King AI outcomes cleanly to laughing, crying, and angry video reactions',
      () {
        var now = DateTime(2026, 12, 15, 14, 0, 0);
        final policy = AIReactionPolicy(
          minCooldown: const Duration(seconds: 8),
          nowProvider: () => now,
          random: Random(0),
        );
        final baseState =
            InitializeGameUseCase().createQuickGameVsAI(playerName: 'Farouk');
        final c5h = game_card.Card.fromRankAndSuit(5, GameConstants.hearts);
        final c5c = game_card.Card.fromRankAndSuit(5, GameConstants.clubs);

        // 1. King AI scores Chkobba -> laughing
        final aiChkobba = TurnOutcome(
          sessionId: 1,
          turnEpoch: 1,
          actorPlayerId: 'ai_1',
          playedCard: c5h,
          capturedCards: [c5c],
          isCapture: true,
          isChkobba: true,
          byAI: true,
          isTimeoutAutoPlay: false,
          roundEnded: false,
          gameEnded: false,
        );
        expect(
          policy.evaluateTurnOutcome(
            outcome: aiChkobba,
            state: baseState,
            personality: AiPersonality.confident,
            mascot: MascotCharacter.king,
          ),
          ReactionId.laughing,
        );

        // 2. Human scores Chkobba against King AI -> angry
        now = now.add(const Duration(seconds: 10));
        final humanChkobba = TurnOutcome(
          sessionId: 1,
          turnEpoch: 2,
          actorPlayerId: 'human_1',
          playedCard: c5h,
          capturedCards: [c5c],
          isCapture: true,
          isChkobba: true,
          byAI: false,
          isTimeoutAutoPlay: false,
          roundEnded: false,
          gameEnded: false,
        );
        expect(
          policy.evaluateTurnOutcome(
            outcome: humanChkobba,
            state: baseState,
            personality: AiPersonality.competitive,
            mascot: MascotCharacter.king,
          ),
          ReactionId.angry,
        );

        // 3. King AI loses match -> crying
        now = now.add(const Duration(seconds: 10));
        final lostState = baseState.copyWith(
          phase: GamePhase.gameEnd,
          winnerPlayerId: baseState.players.first.id,
        );
        final lossOutcome = TurnOutcome(
          sessionId: 1,
          turnEpoch: 3,
          actorPlayerId: 'human_1',
          playedCard: c5h,
          capturedCards: [c5c],
          isCapture: true,
          isChkobba: false,
          byAI: false,
          isTimeoutAutoPlay: false,
          roundEnded: true,
          gameEnded: true,
        );
        expect(
          policy.evaluateTurnOutcome(
            outcome: lossOutcome,
            state: lostState,
            personality: AiPersonality.playful,
            mascot: MascotCharacter.king,
          ),
          ReactionId.crying,
        );
      },
    );

    testWidgets(
      'GameBoardPage triggers synchronized ChkobbaCelebrationAnimation & audio/chkoba_man.mp3 on legal King Chkobba sweep',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        await tester.binding.setSurfaceSize(const Size(844, 390));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final voice = _InstrumentedVoiceAdapter();
        final audio = AudioService.forTesting(
          musicPlayer: _SilentAdapter(),
          sfxPlayers: List.generate(3, (_) => _SilentAdapter()),
          voicePlayer: voice,
          sfxTimeout: const Duration(milliseconds: 50),
        );
        await audio.initialize();
        await audio.enterGame();
        audio.setVoiceGender('male');

        final fiveH = game_card.Card.fromRankAndSuit(5, GameConstants.hearts);
        final twoC = game_card.Card.fromRankAndSuit(2, GameConstants.clubs);
        final fiveS = game_card.Card.fromRankAndSuit(5, GameConstants.spades);

        final used = {fiveH.id, twoC.id, fiveS.id};
        final remaining = game_card.Deck.createFullDeck()
            .where((c) => !used.contains(c.id))
            .toList();
        final now = DateTime(2026, 12, 15, 14, 0, 0);

        final fixedState = GameState(
          gameId: 'chkobba_ui_test',
          phase: GamePhase.playing,
          players: [
            Player.human(id: 'human_1', name: 'Farouk').copyWith(
              hand: [fiveH, twoC],
              isCurrentTurn: true,
            ),
            Player.ai(
              id: 'ai_1',
              name: 'IA',
              aiDifficulty: GameConstants.aiEasy,
            ).copyWith(hand: remaining.take(3).toList()),
          ],
          currentPlayerIndex: 0,
          tableCards: [fiveS],
          deck: remaining.skip(3).toList(),
          captureHistory: const [],
          targetScore: 21,
          roundNumber: 1,
          startTime: now,
          lastActionTime: now,
        );

        final validate = ValidateCaptureUseCase();
        final calc = CalculateScoreUseCase();
        final gp = GameProvider(
          initializeGameUseCase: _FixedInitUseCase(fixedState),
          playCardUseCase: PlayCardUseCase(
            validateCaptureUseCase: validate,
            calculateScoreUseCase: calc,
          ),
          validateCaptureUseCase: validate,
          audioService: audio,
          aiTurnDelay: const Duration(seconds: 10),
          aiMinPacingDelay: Duration.zero,
        );
        addTearDown(() {
          gp.dispose();
          audio.dispose();
        });

        await gp.startQuickGameVsAI(
          playerName: 'Farouk',
          aiDifficulty: GameConstants.aiEasy,
          turnTimeoutSeconds: 0,
          waitForDealing: false,
          autoScheduleAITurn: false,
        );

        final theme = ThemeProvider();
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<ThemeProvider>.value(value: theme),
              ChangeNotifierProvider<GameProvider>.value(value: gp),
            ],
            child: MaterialApp(
              locale: const Locale('fr'),
              supportedLocales: AppLocalizationConfig.supportedLocales,
              localizationsDelegates:
                  AppLocalizationConfig.localizationsDelegates,
              home: GameBoardPage(
                autoStart: false,
                audioService: audio,
              ),
            ),
          ),
        );
        await tester.pump();

        // Sweep the single 5♠ off the table with 5♥ (non-final move => valid Chkobba)
        gp.toggleCardSelection(fiveS);
        await gp.playCard(fiveH, triggerAiTurn: false);
        await tester.pump(); // fires post-frame enqueue
        await tester.pump(); // starts animation ticker & voice
        await tester.pump(const Duration(milliseconds: 500));

        expect(gp.lastTurnOutcome?.isChkobba, isTrue);
        expect(gp.lastTurnOutcome?.isElHaya, isFalse);
        expect(voice.playedAssets, ['audio/chkoba_man.mp3']);
        expect(voice.maxConcurrentPlays, 1);
        expect(find.byType(ChkobbaCelebrationAnimation), findsOneWidget);
        expect(find.text('شكوبة!'), findsAtLeastNWidgets(1));
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );
  });
}

class _FixedInitUseCase extends InitializeGameUseCase {
  final GameState state;
  _FixedInitUseCase(this.state);

  @override
  GameState createQuickGameVsAI({
    required String playerName,
    String aiDifficulty = 'medium',
    int targetScore = 21,
  }) =>
      state;
}
