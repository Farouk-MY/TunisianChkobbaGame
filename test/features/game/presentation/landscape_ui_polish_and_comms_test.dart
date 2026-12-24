import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chkobba_tn/core/constants/game_constants.dart';
import 'package:chkobba_tn/core/localization/app_localization_config.dart';
import 'package:chkobba_tn/core/services/audio_service.dart';
import 'package:chkobba_tn/core/theme/theme_provider.dart';
import 'package:chkobba_tn/features/game/domain/entities/card.dart' as game_card;
import 'package:chkobba_tn/features/game/domain/entities/game_state.dart';
import 'package:chkobba_tn/features/game/domain/entities/player.dart';
import 'package:chkobba_tn/features/game/domain/entities/team.dart';
import 'package:chkobba_tn/features/game/domain/usecases/calculate_score_usecase.dart';
import 'package:chkobba_tn/features/game/domain/usecases/initialize_game_usecase.dart';
import 'package:chkobba_tn/features/game/domain/usecases/play_card_usecase.dart';
import 'package:chkobba_tn/features/game/domain/usecases/validate_capture_usecase.dart';
import 'package:chkobba_tn/features/game/presentation/celebrations/special_event_controllers.dart';
import 'package:chkobba_tn/features/game/presentation/pages/game_board_page.dart';
import 'package:chkobba_tn/features/game/presentation/providers/game_provider.dart';
import 'package:chkobba_tn/features/game/presentation/widgets/chkobba_celebration_animation.dart';
import 'package:chkobba_tn/features/game/presentation/widgets/gameplay_seat_widgets.dart';
import 'package:chkobba_tn/features/game/presentation/widgets/hayya_snake_animation.dart';
import 'package:chkobba_tn/features/reactions/data/quick_message_service.dart';
import 'package:chkobba_tn/features/reactions/data/reaction_service.dart';
import 'package:chkobba_tn/features/reactions/domain/quick_message_models.dart';
import 'package:chkobba_tn/features/reactions/domain/reaction_models.dart';
import 'package:chkobba_tn/features/reactions/presentation/widgets/reaction_video_player.dart';

class _QuietAudioAdapter implements AudioPlayerAdapter {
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

class _FixedInitUseCase extends InitializeGameUseCase {
  final GameState fixedState;
  _FixedInitUseCase(this.fixedState);

  @override
  GameState createQuickGameVsAI({
    required String playerName,
    String aiDifficulty = GameConstants.defaultAiDifficulty,
    int targetScore = GameConstants.defaultTargetScore,
  }) =>
      fixedState;

  @override
  GameState createTeamGameVsAI({
    required String playerName,
    String partnerName = 'Partenaire IA',
    String aiDifficulty = GameConstants.defaultAiDifficulty,
    int targetScore = GameConstants.defaultTargetScore,
  }) =>
      fixedState;
}

class _FakeVideoGateway implements ReactionVideoGateway {
  int _nextId = 500;
  final List<int> createdIds = [];
  final List<int> disposedIds = [];
  final Map<int, VoidCallback> _onCompleted = {};

  void triggerComplete(int id) => _onCompleted[id]?.call();

  @override
  Future<ReactionVideoHandle?> create({
    required String assetPath,
    required double volume,
  }) async {
    final id = _nextId++;
    createdIds.add(id);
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
  Future<bool> replay(int textureId) async => true;

  @override
  Future<void> setVolume(int textureId, double volume) async {}

  @override
  Future<void> disposeTexture(int textureId) async {
    disposedIds.add(textureId);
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

AudioService _makeQuietAudio() {
  return AudioService.forTesting(
    musicPlayer: _QuietAudioAdapter(),
    sfxPlayers: List.generate(3, (_) => _QuietAudioAdapter()),
    sfxTimeout: const Duration(milliseconds: 50),
  );
}

GameState _buildSampleState({
  required bool isTeamMode,
  int tableCount = 8,
}) {
  final allTable = <game_card.Card>[
    game_card.Card.fromRankAndSuit(1, GameConstants.hearts),
    game_card.Card.fromRankAndSuit(2, GameConstants.diamonds),
    game_card.Card.fromRankAndSuit(3, GameConstants.clubs),
    game_card.Card.fromRankAndSuit(4, GameConstants.spades),
    game_card.Card.fromRankAndSuit(5, GameConstants.hearts),
    game_card.Card.fromRankAndSuit(6, GameConstants.clubs),
    game_card.Card.fromRankAndSuit(7, GameConstants.diamonds),
    game_card.Card.fromRankAndSuit(11, GameConstants.spades),
  ].take(tableCount).toList();

  final hand = <game_card.Card>[
    game_card.Card.fromRankAndSuit(12, GameConstants.hearts),
    game_card.Card.fromRankAndSuit(13, GameConstants.diamonds),
    game_card.Card.fromRankAndSuit(7, GameConstants.spades),
  ];
  final oppHand = <game_card.Card>[
    game_card.Card.fromRankAndSuit(2, GameConstants.clubs),
    game_card.Card.fromRankAndSuit(3, GameConstants.hearts),
    game_card.Card.fromRankAndSuit(4, GameConstants.diamonds),
  ];
  final deck = <game_card.Card>[
    game_card.Card.fromRankAndSuit(5, GameConstants.spades),
    game_card.Card.fromRankAndSuit(6, GameConstants.diamonds),
    game_card.Card.fromRankAndSuit(1, GameConstants.clubs),
  ];

  final now = DateTime(2026, 12, 20, 12, 0, 0);

  if (!isTeamMode) {
    return GameState(
      gameId: 'test_1v1',
      players: [
        Player.human(
          id: 'p_human',
          name: 'Farouk',
        ).copyWith(
          hand: hand,
          isCurrentTurn: true,
          score: 7,
          chkobbas: 1,
        ),
        Player.ai(
          id: 'p_ai_top',
          name: 'IA Chkobba',
          aiDifficulty: GameConstants.aiEasy,
        ).copyWith(
          hand: oppHand,
          score: 5,
        ),
      ],
      tableCards: allTable,
      deck: deck,
      currentPlayerIndex: 0,
      phase: GamePhase.playing,
      captureHistory: const [],
      startTime: now,
      lastActionTime: now,
      targetScore: 21,
      roundNumber: 2,
    );
  }

  final p0 = Player.human(
    id: 'p_human',
    name: 'Farouk',
  ).copyWith(
    hand: hand,
    isCurrentTurn: true,
    chkobbas: 1,
  );
  final p1 = Player.ai(
    id: 'p_ai_left',
    name: 'Rival Gauche',
    aiDifficulty: GameConstants.aiEasy,
  ).copyWith(hand: oppHand);
  final p2 = Player.ai(
    id: 'p_ai_top',
    name: 'Partenaire',
    aiDifficulty: GameConstants.aiEasy,
  ).copyWith(hand: oppHand);
  final p3 = Player.ai(
    id: 'p_ai_right',
    name: 'Rival Droite',
    aiDifficulty: GameConstants.aiEasy,
  ).copyWith(hand: oppHand);

  return GameState(
    gameId: 'test_2v2',
    players: [p0, p1, p2, p3],
    teams: [
      Team(id: 'team_1', name: 'Nous', players: [p0, p2], score: 9),
      Team(id: 'team_2', name: 'Eux', players: [p1, p3], score: 6),
    ],
    tableCards: allTable,
    deck: deck,
    currentPlayerIndex: 0,
    phase: GamePhase.playing,
    captureHistory: const [],
    startTime: now,
    lastActionTime: now,
    targetScore: 21,
    roundNumber: 2,
  );
}

GameProvider _makeProvider(GameState state, AudioService audio) {
  final validator = ValidateCaptureUseCase();
  final calc = CalculateScoreUseCase();
  return GameProvider(
    initializeGameUseCase: _FixedInitUseCase(state),
    playCardUseCase: PlayCardUseCase(
      validateCaptureUseCase: validator,
      calculateScoreUseCase: calc,
    ),
    validateCaptureUseCase: validator,
    audioService: audio,
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ReactionVideoPlayer.debugGatewayOverride = null;
  });

  tearDown(() {
    ReactionVideoPlayer.debugGatewayOverride = null;
  });

  group('Responsive Landscape Layout Across All 9 Phone Sizes + Tablet', () {
    const requiredViewports = <Size>[
      Size(568, 320),
      Size(640, 360),
      Size(720, 360),
      Size(800, 360),
      Size(812, 375),
      Size(844, 390),
      Size(852, 393),
      Size(915, 412),
      Size(932, 430),
      Size(1180, 820), // landscape tablet
    ];

    testWidgets(
      '1v1 and 2v2 render cleanly in Red & White themes with 8 table cards and punch-hole safe-area insets across all 10 landscape sizes',
      (tester) async {
        final audio = _makeQuietAudio();
        await audio.initialize();
        final theme = ThemeProvider();

        for (final isTeamMode in [false, true]) {
          final state = _buildSampleState(isTeamMode: isTeamMode, tableCount: 8);
          final gp = _makeProvider(state, audio);
          await gp.startQuickGameVsAI(
            playerName: 'Farouk',
            aiDifficulty: GameConstants.aiEasy,
            turnTimeoutSeconds: 45,
            waitForDealing: false,
            autoScheduleAITurn: false,
            isTeamMode: isTeamMode,
          );
          final reactionService = ReactionService();
          final quickService = QuickMessageService();

          for (final size in requiredViewports) {
            await tester.binding.setSurfaceSize(size);
            await tester.pumpWidget(
              MultiProvider(
                providers: [
                  ChangeNotifierProvider<ThemeProvider>.value(value: theme),
                  ChangeNotifierProvider<GameProvider>.value(value: gp),
                  ChangeNotifierProvider<ReactionService>.value(
                    value: reactionService,
                  ),
                  ChangeNotifierProvider<QuickMessageService>.value(
                    value: quickService,
                  ),
                ],
                child: MaterialApp(
                  locale: const Locale('fr'),
                  supportedLocales: AppLocalizationConfig.supportedLocales,
                  localizationsDelegates:
                      AppLocalizationConfig.localizationsDelegates,
                  home: MediaQuery(
                    data: MediaQueryData(
                      size: size,
                      // Simulate landscape punch-hole camera cutout on left + gesture bar
                      padding: const EdgeInsets.only(
                        left: 34,
                        right: 16,
                        bottom: 10,
                      ),
                    ),
                    child: GameBoardPage(
                      autoStart: false,
                      audioService: audio,
                    ),
                  ),
                ),
              ),
            );
            await tester.pump();
            expect(
              tester.takeException(),
              isNull,
              reason:
                  'Unexpected overflow/exception at $size (isTeamMode=$isTeamMode, Red)',
            );

            // Core seats & controls must be visible and non-overlapping
            expect(find.byType(TopPlayerSeatCapsule), findsOneWidget);
            expect(find.byType(BottomPlayerSeatCapsule), findsOneWidget);
            expect(
              find.byKey(const ValueKey('gameplay_comms_launcher')),
              findsOneWidget,
            );
            expect(
              find.byKey(const ValueKey('table_deck_indicator')),
              findsOneWidget,
            );

            if (isTeamMode) {
              expect(find.byType(SideOpponentSeatPanel), findsNWidgets(2));
              final leftRect = tester.getRect(
                find.byType(SideOpponentSeatPanel).first,
              );
              final rightRect = tester.getRect(
                find.byType(SideOpponentSeatPanel).last,
              );
              expect(leftRect.right, lessThan(rightRect.left));
            } else {
              expect(find.byType(SideOpponentSeatPanel), findsNothing);
            }

            // Toggle to White theme and verify clean rendering too
            await theme.toggleTheme();
            await tester.pump();
            expect(
              tester.takeException(),
              isNull,
              reason:
                  'Unexpected overflow/exception at $size (isTeamMode=$isTeamMode, White)',
            );
            await theme.toggleTheme();
          }

          await gp.endGameSession(reason: GameSessionEndReason.exit);
          gp.dispose();
          reactionService.dispose();
          quickService.dispose();
        }

        await tester.binding.setSurfaceSize(null);
        audio.dispose();
      },
    );
  });

  group('Seat-Originated Reactions, King MP4 Aspect Ratio & Decoder Cap', () {
    testWidgets(
      'reactions originate from all 4 seats simultaneously, honor anti-spam cooldown, and King MP4 uses BoxFit.contain + maxConcurrentDecoders cap',
      (tester) async {
        final fakeGateway = _FakeVideoGateway();
        ReactionVideoPlayer.debugGatewayOverride = fakeGateway;

        await tester.binding.setSurfaceSize(const Size(852, 393));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final audio = _makeQuietAudio();
        await audio.initialize();
        final state = _buildSampleState(isTeamMode: true, tableCount: 4);
        final gp = _makeProvider(state, audio);
        await gp.startQuickGameVsAI(
          playerName: 'Farouk',
          aiDifficulty: GameConstants.aiEasy,
          waitForDealing: false,
          autoScheduleAITurn: false,
          isTeamMode: true,
        );

        final theme = ThemeProvider();
        final reactions = ReactionService();
        final quick = QuickMessageService();

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<ThemeProvider>.value(value: theme),
              ChangeNotifierProvider<GameProvider>.value(value: gp),
              ChangeNotifierProvider<ReactionService>.value(value: reactions),
              ChangeNotifierProvider<QuickMessageService>.value(value: quick),
            ],
            child: MaterialApp(
              locale: const Locale('fr'),
              supportedLocales: AppLocalizationConfig.supportedLocales,
              localizationsDelegates:
                  AppLocalizationConfig.localizationsDelegates,
              home: GameBoardPage(autoStart: false, audioService: audio),
            ),
          ),
        );
        await tester.pump();

        // Trigger simultaneous reactions from all 4 seats:
        // 3 King videos + 1 Queen WebP -> maxConcurrentDecoders = 2 caps native textures!
        final pBottom = reactions.triggerLocalReaction(
          senderId: 'p_human',
          senderName: 'Farouk',
          reactionId: ReactionId.laughing,
          character: MascotCharacter.king,
        );
        final pTop = reactions.triggerLocalReaction(
          senderId: 'p_ai_top',
          senderName: 'Partenaire',
          reactionId: ReactionId.crying,
          character: MascotCharacter.king,
          byAI: true,
        );
        final pLeft = reactions.triggerLocalReaction(
          senderId: 'p_ai_left',
          senderName: 'Rival Gauche',
          reactionId: ReactionId.angry,
          character: MascotCharacter.king,
          byAI: true,
        );
        final pRight = reactions.triggerLocalReaction(
          senderId: 'p_ai_right',
          senderName: 'Rival Droite',
          reactionId: ReactionId.celebration,
          character: MascotCharacter.queen,
          byAI: true,
        );

        expect(pBottom, isNotNull);
        expect(pTop, isNotNull);
        expect(pLeft, isNotNull);
        expect(pRight, isNotNull);

        // Anti-spam cooldown blocks immediate duplicate from local user
        expect(
          reactions.triggerLocalReaction(
            senderId: 'p_human',
            senderName: 'Farouk',
            reactionId: ReactionId.angry,
            character: MascotCharacter.king,
          ),
          isNull,
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 220));
        expect(tester.takeException(), isNull);

        // Verify all 4 seat overlays mounted simultaneously
        for (final ev in reactions.activeBySender.values) {
          expect(
            find.byKey(ValueKey('seat_reaction_${ev.eventKey}')),
            findsOneWidget,
          );
        }

        // Verify concurrent native decoder cap (<= 2 native handles created)
        expect(
          fakeGateway.createdIds.length,
          lessThanOrEqualTo(ReactionVideoPlayer.maxConcurrentDecoders),
        );
        expect(
          ReactionVideoPlayer.debugActiveDecoders,
          lessThanOrEqualTo(ReactionVideoPlayer.maxConcurrentDecoders),
        );

        // Verify King video Texture is wrapped in FittedBox(fit: BoxFit.contain)
        final containBoxes = tester
            .widgetList<FittedBox>(find.byType(FittedBox))
            .where((b) => b.fit == BoxFit.contain)
            .toList();
        expect(containBoxes, isNotEmpty);

        // Dispose board and verify all native textures & decoder slots release to 0
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(
          fakeGateway.disposedIds.length,
          equals(fakeGateway.createdIds.length),
        );
        expect(ReactionVideoPlayer.debugActiveDecoders, equals(0));

        await gp.endGameSession(reason: GameSessionEndReason.exit);
        gp.dispose();
        reactions.dispose();
        quick.dispose();
        audio.dispose();
      },
    );
  });

  group('Quick Speech Bubbles (Derja RTL / FR / EN) & Unified Comms Launcher',
      () {
    test('QuickMessageService enforces allowlist, cooldown, mute, blocklist & RTL detection',
        () {
      var now = DateTime(2026, 12, 20, 14, 0, 0);
      final svc = QuickMessageService(
        displayDuration: const Duration(milliseconds: 2500),
        senderCooldown: const Duration(milliseconds: 2000),
        nowProvider: () => now,
      );

      final payload = svc.triggerLocalQuickMessage(
        senderId: 'u1',
        senderName: 'Farouk',
        phraseId: QuickPhraseId.saha,
        languageCode: 'aeb',
      );
      expect(payload, isNotNull);
      expect(svc.activeBySender['u1']!.displayText, 'صحّة!');
      expect(svc.activeBySender['u1']!.isRtl, isTrue);

      // Cooldown prevents immediate spam
      expect(
        svc.triggerLocalQuickMessage(
          senderId: 'u1',
          senderName: 'Farouk',
          phraseId: QuickPhraseId.maallem,
          languageCode: 'aeb',
        ),
        isNull,
      );

      // Remote allowlist / mute / blocklist
      expect(
        svc.handleRemotePayload(
          {'phraseId': 'evil_script', 'senderId': 'u2'},
          fallbackLanguageCode: 'fr',
        ),
        isFalse,
      );
      expect(
        svc.handleRemotePayload(
          {'phraseId': 'saha', 'senderId': 'u2', 'languageCode': 'fr'},
          fallbackLanguageCode: 'fr',
          chatMuted: true,
        ),
        isFalse,
      );
      expect(
        svc.handleRemotePayload(
          {'phraseId': 'saha', 'senderId': 'u_blocked', 'languageCode': 'en'},
          fallbackLanguageCode: 'en',
          blockedUserIds: {'u_blocked'},
        ),
        isFalse,
      );
      expect(
        svc.handleRemotePayload(
          {
            'phraseId': 'hayyaLina',
            'senderId': 'u2',
            'senderName': 'Yasmine',
            'languageCode': 'aeb',
          },
          fallbackLanguageCode: 'fr',
        ),
        isTrue,
      );
      expect(svc.activeBySender['u2']!.displayText, 'الحيّة لينا!');
      expect(svc.activeBySender['u2']!.isRtl, isTrue);

      svc.dispose();
    });

    testWidgets(
      'quick phrases render seat-originated bubbles across all 4 seats and landscape MatchChatSheet sends/receives RTL & LTR and clears on exit',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(844, 390));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final audio = _makeQuietAudio();
        await audio.initialize();
        final state = _buildSampleState(isTeamMode: true, tableCount: 4);
        final gp = _makeProvider(state, audio);
        await gp.startQuickGameVsAI(
          playerName: 'Farouk',
          aiDifficulty: GameConstants.aiEasy,
          waitForDealing: false,
          autoScheduleAITurn: false,
          isTeamMode: true,
        );

        final theme = ThemeProvider();
        final reactions = ReactionService();
        final quick = QuickMessageService();

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<ThemeProvider>.value(value: theme),
              ChangeNotifierProvider<GameProvider>.value(value: gp),
              ChangeNotifierProvider<ReactionService>.value(value: reactions),
              ChangeNotifierProvider<QuickMessageService>.value(value: quick),
            ],
            child: MaterialApp(
              locale: const Locale('fr'),
              supportedLocales: AppLocalizationConfig.supportedLocales,
              localizationsDelegates:
                  AppLocalizationConfig.localizationsDelegates,
              home: GameBoardPage(autoStart: false, audioService: audio),
            ),
          ),
        );
        await tester.pump();

        // 1. Open Quick Phrases popover via unified launcher and send Tunisian Derja chip
        await tester.tap(
          find.byKey(const ValueKey('comms_btn_quick_phrases')),
        );
        await tester.pump();
        expect(
          find.byKey(const ValueKey('gameplay_comms_popover')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('quick_phrase_aeb_saha')));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('صحّة!'), findsOneWidget);

        // 2. Also fire bubbles from Top (FR), Left (EN), Right (Derja)
        quick.triggerLocalQuickMessage(
          senderId: 'p_ai_top',
          senderName: 'Partenaire',
          phraseId: QuickPhraseId.yaatikSaha,
          languageCode: 'fr',
          byAI: true,
        );
        quick.triggerLocalQuickMessage(
          senderId: 'p_ai_left',
          senderName: 'Rival Gauche',
          phraseId: QuickPhraseId.yallaBina,
          languageCode: 'en',
          byAI: true,
        );
        quick.triggerLocalQuickMessage(
          senderId: 'p_ai_right',
          senderName: 'Rival Droite',
          phraseId: QuickPhraseId.hayyaLina,
          languageCode: 'aeb',
          byAI: true,
        );
        await tester.pump(const Duration(milliseconds: 220));
        expect(find.text('Bravo !'), findsOneWidget);
        expect(find.text("Let's go!"), findsOneWidget);
        expect(find.text('الحيّة لينا!'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // 3. Open Landscape Match Chat via unified launcher, send Arabic RTL + French LTR
        await tester.tap(find.byKey(const ValueKey('comms_btn_match_chat')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('match_chat_landscape_panel')),
          findsOneWidget,
        );
        final panelRect = tester.getRect(
          find.byKey(const ValueKey('match_chat_landscape_panel')),
        );
        // Right-docked landscape panel leaves left table visible
        // (Container rect includes 6+8=14px horizontal margin around 246..360px box)
        expect(panelRect.left, greaterThan(350));
        expect(panelRect.width, inInclusiveRange(246, 380));

        await tester.enterText(
          find.byKey(const ValueKey('match_chat_input')),
          'يعطيك الصحّة!',
        );
        await tester.tap(find.byKey(const ValueKey('match_chat_send_button')));
        await tester.pumpAndSettle();
        expect(find.text('يعطيك الصحّة!'), findsOneWidget);

        await tester.enterText(
          find.byKey(const ValueKey('match_chat_input')),
          'Super manche!',
        );
        await tester.tap(find.byKey(const ValueKey('match_chat_send_button')));
        await tester.pumpAndSettle();
        expect(find.text('Super manche!'), findsOneWidget);

        // Close chat via outside barrier
        await tester.tapAt(const Offset(60, 180));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('match_chat_landscape_panel')),
          findsNothing,
        );

        // Auto-expiry clears all quick bubbles after 3s
        await tester.pump(const Duration(milliseconds: 3200));
        expect(quick.activeBySender, isEmpty);

        // Exit cleans everything safely
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await gp.endGameSession(reason: GameSessionEndReason.exit);
        gp.dispose();
        reactions.dispose();
        quick.dispose();
        audio.dispose();
      },
    );
  });

  group('Synchronized Chkobba & Hayya Celebrations Across Compact Landscape', () {
    testWidgets(
      'ChkobbaCelebrationAnimation and HayyaSnakeAnimation render cleanly at 568x320 and 852x393',
      (tester) async {
        final sevenDiamonds =
            game_card.Card.fromRankAndSuit(7, GameConstants.diamonds);
        final aceHearts =
            game_card.Card.fromRankAndSuit(1, GameConstants.hearts);

        for (final size in const [Size(568, 320), Size(852, 393)]) {
          await tester.binding.setSurfaceSize(size);
          final chkobbaPayload = SpecialEventPayload(
            eventId: 'chk_${size.width}',
            kind: SpecialEventKind.chkobba,
            character: MascotCharacter.king,
            isPositiveForLocal: true,
            actorName: 'Farouk',
            playedCard: sevenDiamonds,
            capturedCards: [aceHearts, sevenDiamonds],
          );

          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: ChkobbaCelebrationAnimation(
                  progress: const AlwaysStoppedAnimation(0.24),
                  payload: chkobbaPayload,
                ),
              ),
            ),
          );
          await tester.pump();
          expect(find.text('شكوبة!'), findsAtLeastNWidgets(1));
          expect(tester.takeException(), isNull);

          final hayyaPayload = SpecialEventPayload(
            eventId: 'hay_${size.width}',
            kind: SpecialEventKind.hayya,
            character: MascotCharacter.queen,
            isPositiveForLocal: true,
            actorName: 'Yasmine',
            playedCard: sevenDiamonds,
            capturedCards: [sevenDiamonds],
          );
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: HayyaSnakeAnimation(
                  progress: const AlwaysStoppedAnimation(0.32),
                  payload: hayyaPayload,
                ),
              ),
            ),
          );
          await tester.pump();
          expect(find.text('الحيّة!'), findsAtLeastNWidgets(1));
          expect(tester.takeException(), isNull);
        }

        await tester.binding.setSurfaceSize(null);
      },
    );
  });
}
