import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chkobba_tn/core/constants/game_constants.dart';
import 'package:chkobba_tn/core/localization/app_localization_config.dart';
import 'package:chkobba_tn/core/services/audio_service.dart';
import 'package:chkobba_tn/core/theme/theme_provider.dart';
import 'package:chkobba_tn/features/game/domain/entities/card.dart'
    as game_card;
import 'package:chkobba_tn/features/game/domain/entities/game_state.dart';
import 'package:chkobba_tn/features/game/domain/entities/player.dart';
import 'package:chkobba_tn/features/game/domain/usecases/calculate_score_usecase.dart';
import 'package:chkobba_tn/features/game/domain/usecases/initialize_game_usecase.dart';
import 'package:chkobba_tn/features/game/domain/usecases/play_card_usecase.dart';
import 'package:chkobba_tn/features/game/domain/usecases/validate_capture_usecase.dart';
import 'package:chkobba_tn/features/game/presentation/pages/game_board_page.dart';
import 'package:chkobba_tn/features/game/presentation/providers/game_provider.dart';
import 'package:chkobba_tn/features/game/presentation/widgets/game_setup_dialog.dart';
import 'package:chkobba_tn/features/game/presentation/widgets/hayya_snake_animation.dart';
import 'package:chkobba_tn/features/game/presentation/widgets/playing_card_widget.dart';
import 'package:chkobba_tn/features/game/presentation/widgets/round_score_board.dart';

class _QuietAudioPlayerAdapter implements AudioPlayerAdapter {
  final List<String> playedAssets = <String>[];

  @override
  Future<void> dispose() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> playAsset(String assetPath) async {
    playedAssets.add(assetPath);
  }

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

class _FixedInitGameUseCase extends InitializeGameUseCase {
  final GameState initialState;
  _FixedInitGameUseCase(this.initialState);

  @override
  GameState createQuickGameVsAI({
    required String playerName,
    String aiDifficulty = 'medium',
    int targetScore = 21,
  }) =>
      initialState;
}

AudioService _makeQuietAudio() {
  return AudioService.forTesting(
    musicPlayer: _QuietAudioPlayerAdapter(),
    sfxPlayers: List.generate(3, (_) => _QuietAudioPlayerAdapter()),
    sfxTimeout: const Duration(milliseconds: 50),
  );
}

GameState _buildControlledState({
  required List<game_card.Card> humanHand,
  required List<game_card.Card> tableCards,
}) {
  final now = DateTime(2026, 1, 1, 12, 0, 0);
  final usedIds = <String>{
    ...humanHand.map((c) => c.id),
    ...tableCards.map((c) => c.id),
  };
  final remaining = game_card.Deck.createFullDeck()
      .where((c) => !usedIds.contains(c.id))
      .toList();
  final aiHand = remaining.take(3).toList();
  final deck = remaining.skip(3).toList();

  return GameState(
    gameId: 'drag_test',
    phase: GamePhase.playing,
    players: [
      Player.human(id: 'human_1', name: 'Farouk').copyWith(
        hand: humanHand,
        isCurrentTurn: true,
      ),
      Player.ai(
        id: 'ai_1',
        name: 'IA',
        aiDifficulty: GameConstants.aiEasy,
      ).copyWith(hand: aiHand),
    ],
    currentPlayerIndex: 0,
    tableCards: tableCards,
    deck: deck,
    captureHistory: const [],
    targetScore: 21,
    roundNumber: 1,
    startTime: now,
    lastActionTime: now,
  );
}

GameProvider _buildFixedProvider(
  GameState fixedState,
  AudioService audio,
) {
  final validateCapture = ValidateCaptureUseCase();
  final calculateScore = CalculateScoreUseCase();
  return GameProvider(
    initializeGameUseCase: _FixedInitGameUseCase(fixedState),
    playCardUseCase: PlayCardUseCase(
      validateCaptureUseCase: validateCapture,
      calculateScoreUseCase: calculateScore,
    ),
    validateCaptureUseCase: validateCapture,
    audioService: audio,
    aiTurnDelay: const Duration(seconds: 10),
    aiMinPacingDelay: Duration.zero,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Continuous drag-and-drop multi-card capture', () {
    testWidgets(
      'dragging 7 over 3 then 4 captures [3, 4] and updates board legally',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(844, 390));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final sevenS = game_card.Card.fromRankAndSuit(7, GameConstants.spades);
        final twoH = game_card.Card.fromRankAndSuit(2, GameConstants.hearts);
        final threeD =
            game_card.Card.fromRankAndSuit(3, GameConstants.diamonds);
        final fourC = game_card.Card.fromRankAndSuit(4, GameConstants.clubs);
        final nineH = game_card.Card.fromRankAndSuit(
            12, GameConstants.hearts); // value 8? Use Queen rank 12 = value 8

        final fixedState = _buildControlledState(
          humanHand: [sevenS, twoH],
          tableCards: [threeD, fourC, nineH],
        );

        final audio = _makeQuietAudio();
        await audio.initialize();
        final gp = _buildFixedProvider(fixedState, audio);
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

        final handFinder = find.byKey(ValueKey('hand_card_${sevenS.id}'));
        final threeFinder = find.byWidgetPredicate(
          (w) => w is PlayingCardWidget && w.card == threeD,
        );
        final fourFinder = find.byWidgetPredicate(
          (w) => w is PlayingCardWidget && w.card == fourC,
        );

        expect(handFinder, findsOneWidget);
        expect(threeFinder, findsOneWidget);
        expect(fourFinder, findsOneWidget);

        final start = tester.getCenter(handFinder);
        final threePos = tester.getCenter(threeFinder);
        final fourPos = tester.getCenter(fourFinder);

        final gesture = await tester.startGesture(start);
        await gesture.moveBy(const Offset(0, -32));
        await tester.pump();

        await gesture.moveTo(threePos);
        await tester.pump();
        expect(gp.selectedCards, [threeD]);

        await gesture.moveTo(fourPos);
        await tester.pump();
        expect(gp.selectedCards, [threeD, fourC]);

        await gesture.up();
        await tester.pump(const Duration(milliseconds: 50));

        expect(gp.gameState!.tableCards, [nineH]);
        expect(
          gp.gameState!.players[0].capturedCards,
          containsAll([sevenS, threeD, fourC]),
        );
        expect(gp.gameState!.players[0].hand, [twoH]);

        await gp.endGameSession(reason: GameSessionEndReason.exit);
        gp.dispose();
        audio.dispose();
      },
    );

    testWidgets(
      'drag enforces single-match priority and cancels cleanly when released outside table',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(844, 390));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final sevenH = game_card.Card.fromRankAndSuit(7, GameConstants.hearts);
        final sevenC = game_card.Card.fromRankAndSuit(7, GameConstants.clubs);
        final threeD =
            game_card.Card.fromRankAndSuit(3, GameConstants.diamonds);
        final fourC = game_card.Card.fromRankAndSuit(4, GameConstants.clubs);

        final fixedState = _buildControlledState(
          humanHand: [sevenH],
          tableCards: [sevenC, threeD, fourC],
        );

        final audio = _makeQuietAudio();
        await audio.initialize();
        final gp = _buildFixedProvider(fixedState, audio);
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

        final handFinder = find.byKey(ValueKey('hand_card_${sevenH.id}'));
        final threePos = tester.getCenter(
          find.byWidgetPredicate(
              (w) => w is PlayingCardWidget && w.card == threeD),
        );
        final fourPos = tester.getCenter(
          find.byWidgetPredicate(
              (w) => w is PlayingCardWidget && w.card == fourC),
        );

        // Attempt illegal [3, 4] capture while [7] exists on table
        final gesture1 =
            await tester.startGesture(tester.getCenter(handFinder));
        await gesture1.moveBy(const Offset(0, -30));
        await tester.pump();
        await gesture1.moveTo(threePos);
        await tester.pump();
        await gesture1.moveTo(fourPos);
        await tester.pump();
        await gesture1.up();
        await tester.pump(const Duration(milliseconds: 50));

        // State must remain completely unchanged
        expect(gp.gameState!.players[0].hand, [sevenH]);
        expect(gp.gameState!.tableCards, [sevenC, threeD, fourC]);

        // Cancel cleanly by dropping outside felt bounds (top-left corner)
        final gesture2 =
            await tester.startGesture(tester.getCenter(handFinder));
        await gesture2.moveBy(const Offset(0, -30));
        await tester.pump();
        await gesture2.moveTo(threePos);
        await tester.pump();
        expect(gp.selectedCards, [threeD]);
        await gesture2.moveTo(const Offset(4, 4));
        await tester.pump();
        await gesture2.up();
        await tester.pump();

        expect(gp.selectedCards, isEmpty);
        expect(gp.gameState!.players[0].hand, [sevenH]);

        await gp.endGameSession(reason: GameSessionEndReason.exit);
        gp.dispose();
        audio.dispose();
      },
    );
  });

  group('Dealing gate, themes, face cards, scoreboard & responsive board', () {
    testWidgets(
      'dealing completes before timer starts and route removal terminates session cleanly',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(640, 360));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final audio = _makeQuietAudio();
        await audio.initialize();
        final fixedState = _buildControlledState(
          humanHand: [
            game_card.Card.fromRankAndSuit(1, GameConstants.hearts),
            game_card.Card.fromRankAndSuit(5, GameConstants.clubs),
            game_card.Card.fromRankAndSuit(11, GameConstants.spades),
          ],
          tableCards: [
            game_card.Card.fromRankAndSuit(2, GameConstants.diamonds),
            game_card.Card.fromRankAndSuit(4, GameConstants.hearts),
          ],
        );
        final gp = _buildFixedProvider(fixedState, audio);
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
                config: const GameConfig(
                  playerCount: 2,
                  targetScore: 21,
                  aiDifficulty: GameConstants.aiEasy,
                  playerName: 'Farouk',
                  isTeamMode: false,
                  turnTimeoutSeconds: 45,
                ),
                audioService: audio,
                autoStart: true,
              ),
            ),
          ),
        );

        await tester.pump();
        expect(gp.isDealing, isTrue);
        expect(gp.isTimerRunning, isFalse);

        // Allow newly mounted CardDealingAnimation ticker to start at t=0,
        // complete its 1950ms flight, then fire its 180ms completion buffer.
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 2050));
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pump();

        expect(gp.isDealing, isFalse);
        expect(gp.sessionPhase, GameSessionPhase.playing);
        expect(gp.isTimerRunning, isTrue);
        expect(find.byKey(const ValueKey('turn_timer_badge')), findsOneWidget);
        expect(find.text('45'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Remove route -> dispose triggers clean session termination & controller disposal
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();

        expect(gp.isSessionActive, isFalse);
        expect(gp.isTimerRunning, isFalse);
        expect(tester.takeException(), isNull);

        gp.dispose();
        audio.dispose();
      },
    );

    testWidgets(
      'PlayingCardWidget uses KAWEL/MOUJIRA/RAY and RoundScoreBoard displays Bermila & real names across viewports',
      (tester) async {
        final audio = _makeQuietAudio();
        await audio.initialize();
        final fixedState = _buildControlledState(
          humanHand: [
            game_card.Card.fromRankAndSuit(11, GameConstants.hearts),
            game_card.Card.fromRankAndSuit(12, GameConstants.diamonds),
            game_card.Card.fromRankAndSuit(13, GameConstants.spades),
          ],
          tableCards: [
            game_card.Card.fromRankAndSuit(3, GameConstants.clubs),
            game_card.Card.fromRankAndSuit(4, GameConstants.diamonds),
          ],
        );
        final gp = _buildFixedProvider(fixedState, audio);
        await gp.startQuickGameVsAI(
          playerName: 'Farouk',
          aiDifficulty: GameConstants.aiEasy,
          turnTimeoutSeconds: 30,
          waitForDealing: false,
          autoScheduleAITurn: false,
        );
        final theme = ThemeProvider();

        for (final size in const [
          Size(640, 360),
          Size(844, 390),
          Size(1280, 800),
        ]) {
          await tester.binding.setSurfaceSize(size);
          await tester.pumpWidget(
            MultiProvider(
              providers: [
                ChangeNotifierProvider<ThemeProvider>.value(value: theme),
                ChangeNotifierProvider<GameProvider>.value(value: gp),
              ],
              child: MaterialApp(
                home: GameBoardPage(
                  autoStart: false,
                  audioService: audio,
                ),
              ),
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
          expect(find.text('KAWEL'), findsOneWidget);
          expect(find.text('MOUJIRA'), findsOneWidget);
          expect(find.text('RAY'), findsOneWidget);
          expect(find.text('Fante'), findsNothing);
          expect(find.text('Cavallo'), findsNothing);
          expect(find.text('Re'), findsNothing);

          // Toggle to White theme and verify zero errors/overflow
          await theme.toggleTheme();
          await tester.pump();
          expect(tester.takeException(), isNull);
          await theme.toggleTheme();
        }

        // Verify RoundScoreBoard displays real player names, 7 de Dinari & Bermila
        await tester.binding.setSurfaceSize(const Size(640, 360));
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('fr'),
            supportedLocales: AppLocalizationConfig.supportedLocales,
            localizationsDelegates:
                AppLocalizationConfig.localizationsDelegates,
            home: Scaffold(
              body: RoundScoreBoard(
                humanPlayer: fixedState.players[0].copyWith(
                  capturedCards: [
                    game_card.Card.fromRankAndSuit(7, GameConstants.diamonds),
                    game_card.Card.fromRankAndSuit(6, GameConstants.hearts),
                  ],
                  score: 5,
                ),
                aiPlayer: fixedState.players[1].copyWith(
                  capturedCards: [
                    game_card.Card.fromRankAndSuit(7, GameConstants.clubs),
                  ],
                  score: 2,
                ),
                isGameEnd: false,
                isHumanWinner: true,
                isRedTheme: false,
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.text('FAROUK'), findsOneWidget);
        expect(find.text('El Haya (7♦)'), findsOneWidget);
        expect(find.textContaining('Bermila'), findsOneWidget);
        expect(find.text('Settebello'), findsNothing);
        expect(find.text('VOUS'), findsNothing);
        expect(tester.takeException(), isNull);

        await tester.binding.setSurfaceSize(null);
        await gp.endGameSession(reason: GameSessionEndReason.exit);
        gp.dispose();
        audio.dispose();
      },
    );

    testWidgets(
      'capturing El Haya (7 of Diamonds) triggers EL HAYA celebration & male/female voice',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(844, 390));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final music = _QuietAudioPlayerAdapter();
        final sfxPlayers = List.generate(3, (_) => _QuietAudioPlayerAdapter());
        final audio = AudioService.forTesting(
          musicPlayer: music,
          sfxPlayers: sfxPlayers,
          sfxTimeout: const Duration(milliseconds: 50),
        );
        await audio.initialize();
        await audio.enterGame();
        audio.setVoiceGender('female');

        final sevenH = game_card.Card.fromRankAndSuit(7, GameConstants.hearts);
        final sevenD =
            game_card.Card.fromRankAndSuit(7, GameConstants.diamonds);
        final fiveC = game_card.Card.fromRankAndSuit(5, GameConstants.clubs);

        final fixedState = _buildControlledState(
          humanHand: [sevenH, fiveC],
          tableCards: [sevenD, fiveC],
        );
        final gp = _buildFixedProvider(fixedState, audio);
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

        // Tap 7♦ on table then tap 7♥ in hand to capture El Haya (not clearing table)
        gp.toggleCardSelection(sevenD);
        await gp.playCard(sevenH, triggerAiTurn: false);
        await tester.pump();
        await audio.flushVoiceQueueForTesting();
        await audio.flushSfxQueueForTesting();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 520));

        expect(gp.lastTurnOutcome?.isElHaya, isTrue);
        expect(gp.lastTurnOutcome?.isChkobba, isFalse);
        expect(
          sfxPlayers.expand((p) => p.playedAssets),
          contains('audio/Haya_women.mp3'),
        );
        expect(find.byType(HayyaSnakeAnimation), findsOneWidget);
        expect(find.text('الحيّة!'), findsAtLeastNWidgets(1));

        await tester.pumpWidget(const SizedBox.shrink());
        gp.dispose();
        audio.dispose();
      },
    );
  });
}
