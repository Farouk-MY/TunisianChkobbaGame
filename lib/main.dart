import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'core/localization/app_directionality.dart';
import 'core/localization/app_localization_config.dart';
import 'core/localization/locale_provider.dart';
import 'core/theme/theme_provider.dart';
import 'core/services/audio_service.dart';
import 'core/services/app_settings_provider.dart';
import 'core/services/push_notification_service.dart';
import 'core/services/supabase_service.dart';
import 'core/services/auth_service.dart';
import 'core/services/profile_service.dart';
import 'features/splash/presentation/pages/splash_page.dart';
import 'features/auth/presentation/pages/login_page.dart';
import 'features/home/presentation/pages/home_page.dart';
import 'features/home/presentation/pages/game_history_page.dart';
import 'features/settings/presentation/pages/settings_page.dart';
import 'features/game/presentation/pages/rules_page.dart';
import 'features/tutorial/presentation/pages/tutorial_page.dart';
import 'features/game/presentation/providers/game_provider.dart';
import 'features/game/domain/usecases/initialize_game_usecase.dart';
import 'features/game/domain/usecases/play_card_usecase.dart';
import 'features/game/domain/usecases/validate_capture_usecase.dart';
import 'features/game/domain/usecases/calculate_score_usecase.dart';
import 'features/ai/ai_engine/litert_model_runner.dart';
import 'features/multiplayer/presentation/pages/lobby_page.dart';
import 'features/multiplayer/presentation/pages/online_game_page.dart';
import 'features/multiplayer/presentation/providers/online_game_provider.dart';
import 'features/profile/data/services/statistics_service.dart';
import 'features/profile/presentation/pages/profile_page.dart';
import 'features/profile/presentation/pages/statistics_page.dart';
import 'features/leaderboard/presentation/pages/leaderboard_page.dart';
import 'features/reactions/data/quick_message_service.dart';
import 'features/reactions/data/reaction_service.dart';
import 'features/social/data/social_provider.dart';
import 'features/social/presentation/pages/friends_page.dart';
import 'features/social/presentation/pages/notifications_page.dart';
import 'features/wallet/data/wallet_provider.dart';
import 'features/wallet/presentation/pages/wallet_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Enable edge-to-edge full-screen rendering and lock landscape mode
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  // Initialize Supabase
  await SupabaseService.initialize();

  runApp(const ChkobaApp());
}

class ChkobaApp extends StatelessWidget {
  const ChkobaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // Theme Provider
        ChangeNotifierProvider(
          create: (_) => ThemeProvider(),
        ),

        // Auth Provider
        ChangeNotifierProvider(
          create: (_) => AuthService(),
        ),

        // Persistent Account-Scoped Localization Provider (en / fr / aeb RTL)
        ChangeNotifierProxyProvider<AuthService, LocaleProvider>(
          create: (_) => LocaleProvider()..initialize(),
          update: (_, auth, localeProvider) {
            final lp = localeProvider ?? LocaleProvider();
            Future.microtask(
              () => lp.syncWithAccount(
                userId: auth.userId,
                isAnonymous: auth.isAnonymous,
              ),
            );
            return lp;
          },
        ),

        // Profile Provider (caching layer over Supabase)
        ChangeNotifierProxyProvider<AuthService, ProfileService>(
          create: (_) => ProfileService(),
          update: (_, auth, profile) {
            final p = profile ?? ProfileService();
            final userId = auth.userId;
            if (userId != null && p.loadedUserId != userId) {
              Future.microtask(() async {
                await p.load(userId);
                AudioService().setVoiceGender(p.gender);
              });
            } else if (userId != null && p.loaded) {
              AudioService().setVoiceGender(p.gender);
            } else if (userId == null && (p.loaded || p.loadedUserId != null)) {
              Future.microtask(p.clear);
            }
            return p;
          },
        ),

        // Persistent Account-Scoped Gameplay & Reaction Settings Provider
        ChangeNotifierProxyProvider<AuthService, AppSettingsProvider>(
          create: (_) => AppSettingsProvider()..initialize(),
          update: (_, auth, settingsProvider) {
            final sp = settingsProvider ?? AppSettingsProvider();
            Future.microtask(
              () => sp.syncWithAccount(
                userId: auth.userId,
                isAnonymous: auth.isAnonymous,
              ),
            );
            return sp;
          },
        ),

        // Persistent Account-Scoped Career Statistics & Match History
        ChangeNotifierProxyProvider<AuthService, StatisticsService>(
          create: (_) => StatisticsService(),
          update: (_, auth, statsService) {
            final ss = statsService ?? StatisticsService();
            Future.microtask(
              () => ss.syncWithAccount(
                userId: auth.userId,
                isAnonymous: auth.isAnonymous,
              ),
            );
            return ss;
          },
        ),

        // Animated Mascot Reaction Coordinator
        ChangeNotifierProvider(
          create: (_) => ReactionService(),
        ),

        // Seat-Originated Quick Speech Bubble Coordinator
        ChangeNotifierProvider(
          create: (_) => QuickMessageService(),
        ),

        // Server-Backed Virtual Coin Wallet
        ChangeNotifierProxyProvider<AuthService, WalletProvider>(
          create: (_) => WalletProvider(),
          update: (_, auth, walletProvider) {
            final wp = walletProvider ?? WalletProvider();
            Future.microtask(
              () => wp.syncWithAccount(
                userId: auth.userId,
                isAnonymous: auth.isAnonymous,
              ),
            );
            return wp;
          },
        ),

        // Friends, Invitations & Realtime Notifications Provider
        ChangeNotifierProxyProvider<AuthService, SocialProvider>(
          create: (_) => SocialProvider(),
          update: (_, auth, socialProvider) {
            final sp = socialProvider ?? SocialProvider();
            final authenticatedId =
                (!auth.isAnonymous && auth.userId != null) ? auth.userId : null;
            Future.microtask(() async {
              await sp.syncWithAccount(userId: authenticatedId);
              if (authenticatedId != null) {
                await PushNotificationService()
                    .syncDeviceTokenIfConfigured(authenticatedId);
              }
            });
            return sp;
          },
        ),

        // Game Provider
        ChangeNotifierProvider(
          create: (_) {
            final validateCaptureUseCase = ValidateCaptureUseCase();
            final calculateScoreUseCase = CalculateScoreUseCase();

            return GameProvider(
              initializeGameUseCase: InitializeGameUseCase(),
              playCardUseCase: PlayCardUseCase(
                validateCaptureUseCase: validateCaptureUseCase,
                calculateScoreUseCase: calculateScoreUseCase,
              ),
              validateCaptureUseCase: validateCaptureUseCase,
              modelRunnerFactory: () => LiteRtModelRunner(),
              audioService: AudioService(),
            );
          },
        ),

        // Online Game Provider
        ChangeNotifierProvider(
          create: (_) {
            final validateCapture = ValidateCaptureUseCase();
            final calculateScore = CalculateScoreUseCase();
            return OnlineGameProvider(
              initializeGameUseCase: InitializeGameUseCase(),
              playCardUseCase: PlayCardUseCase(
                validateCaptureUseCase: validateCapture,
                calculateScoreUseCase: calculateScore,
              ),
              validateCaptureUseCase: validateCapture,
            );
          },
        ),
      ],
      child: _AppLifecycleBridge(
        child: Consumer2<ThemeProvider, LocaleProvider>(
          builder: (context, themeProvider, localeProvider, child) {
            return MaterialApp(
              onGenerateTitle: (ctx) => ctx.l10n.appTitle,
              debugShowCheckedModeBanner: false,
              locale: localeProvider.locale,
              supportedLocales: AppLocalizationConfig.supportedLocales,
              localizationsDelegates:
                  AppLocalizationConfig.localizationsDelegates,
              theme: themeProvider.currentTheme,
              builder: (context, appChild) {
                return Directionality(
                  textDirection: AppDirectionalityPolicy.textDirectionFor(
                    localeProvider.locale,
                  ),
                  child: appChild ?? const SizedBox.shrink(),
                );
              },
              initialRoute: '/',
              routes: {
                '/': (context) => const SplashPage(),
                '/login': (context) => const LoginPage(),
                '/home': (context) => const ChkobaHomePage(),
                '/history': (context) => const GameHistoryPage(),
                '/settings': (context) => const SettingsPage(),
                '/rules': (context) => const RulesPage(),
                '/tutorial': (context) => const TutorialPage(),
                '/lobby': (context) => const LobbyPage(),
                '/online-game': (context) => const OnlineGamePage(),
                '/profile': (context) => const ProfilePage(),
                '/statistics': (context) => const StatisticsPage(),
                '/leaderboard': (context) => const LeaderboardPage(),
                '/wallet': (context) => const WalletPage(),
                '/friends': (context) => const FriendsPage(),
                '/notifications': (context) => const NotificationsPage(),
              },
            );
          },
        ),
      ),
    );
  }
}

class _AppLifecycleBridge extends StatefulWidget {
  const _AppLifecycleBridge({required this.child});

  final Widget child;

  @override
  State<_AppLifecycleBridge> createState() => _AppLifecycleBridgeState();
}

class _AppLifecycleBridgeState extends State<_AppLifecycleBridge>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    unawaited(AudioService().handleAppLifecycleState(state));
    if (!mounted) return;
    context.read<GameProvider>().handleAppLifecycleState(state);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
