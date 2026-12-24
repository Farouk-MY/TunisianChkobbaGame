import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chkobba_tn/core/constants/game_constants.dart';
import 'package:chkobba_tn/core/localization/app_localization_config.dart';
import 'package:chkobba_tn/core/localization/locale_provider.dart';
import 'package:chkobba_tn/core/services/app_settings_provider.dart';
import 'package:chkobba_tn/core/services/profile_service.dart';
import 'package:chkobba_tn/core/theme/theme_provider.dart';
import 'package:chkobba_tn/features/game/presentation/widgets/game_setup_dialog.dart';
import 'package:chkobba_tn/features/home/presentation/pages/home_page.dart';
import 'package:chkobba_tn/features/profile/data/services/statistics_service.dart';
import 'package:chkobba_tn/features/social/data/social_provider.dart';
import 'package:chkobba_tn/features/splash/presentation/pages/splash_page.dart';
import 'package:chkobba_tn/features/wallet/data/wallet_provider.dart';

class _TestWalletGateway implements WalletGateway {
  @override
  Future<WalletSummary> getOrInitWallet() async => const WalletSummary();
  @override
  Future<Map<String, dynamic>> claimDailyReward(String key) async => const {};
  @override
  Future<List<WalletTransaction>> fetchTransactions(String userId) async =>
      const [];
}

class _TestSocialGateway implements SocialGateway {
  @override
  Future<String> fetchMyFriendCode(String userId) async => 'CHK-000000';
  @override
  Future<List<SocialPlayerSummary>> searchPlayers(String q) async => const [];
  @override
  Future<List<FriendshipEntry>> fetchFriendships(String u) async => const [];
  @override
  Future<List<SocialPlayerSummary>> fetchBlockedUsers(String u) async =>
      const [];
  @override
  Future<List<MatchInvitationEntry>> fetchPendingInvitations(String u) async =>
      const [];
  @override
  Future<List<AppNotificationEntry>> fetchNotifications(String u) async =>
      const [];
  @override
  Future<void> sendFriendRequest(String t) async {}
  @override
  Future<void> respondFriendRequest(String id, bool a) async {}
  @override
  Future<void> cancelFriendRequest(String id) async {}
  @override
  Future<void> removeFriend(String f) async {}
  @override
  Future<void> blockUser(String t) async {}
  @override
  Future<void> unblockUser(String t) async {}
  @override
  Future<void> sendMatchInvitation(String r, String m) async {}
  @override
  Future<Map<String, dynamic>> respondMatchInvitation(String i, bool a) async =>
      const {};
  @override
  Future<void> markAllNotificationsRead(String u) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Nouvelle Partie setup sheet', () {
    testWidgets(
      'displays 11/21/31 scores, timer presets, 1v1 and 2v2 modes, and returns configured GameConfig',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(640, 360));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        GameConfig? result;
        final themeProvider = ThemeProvider();
        final appSettings = AppSettingsProvider();

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
              ChangeNotifierProvider<AppSettingsProvider>.value(
                value: appSettings,
              ),
            ],
            child: MaterialApp(
              locale: const Locale('fr'),
              supportedLocales: AppLocalizationConfig.supportedLocales,
              localizationsDelegates:
                  AppLocalizationConfig.localizationsDelegates,
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () async {
                        result = await GameSetupDialog.show(context);
                      },
                      child: const Text('Open'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('mode_1v1')), findsOneWidget);
        expect(find.byKey(const ValueKey('mode_2v2')), findsOneWidget);
        expect(find.text('11'), findsOneWidget);
        expect(find.text('21'), findsOneWidget);
        expect(find.text('31'), findsOneWidget);
        expect(find.text('16'), findsNothing);

        expect(find.byKey(const ValueKey('timer_0')), findsOneWidget);
        expect(find.byKey(const ValueKey('timer_30')), findsOneWidget);
        expect(find.byKey(const ValueKey('timer_45')), findsOneWidget);
        expect(find.byKey(const ValueKey('timer_60')), findsOneWidget);

        // Toggle 2 VS 2 mode, select 31 points, 45s timer, Hard difficulty, and custom name
        await tester.tap(find.byKey(const ValueKey('mode_2v2')));
        await tester.pump();
        await tester.enterText(find.byType(TextField), 'Amine');
        await tester.tap(find.byKey(const ValueKey('score_31')));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('timer_45')));
        await tester.pump();
        await tester
            .tap(find.byKey(const ValueKey('diff_${GameConstants.aiHard}')));
        await tester.pump();

        expect(
          find.byKey(const ValueKey('diff_${GameConstants.aiExpert}')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const ValueKey('start_game_button')));
        await tester.pumpAndSettle();

        expect(result, isNotNull);
        expect(result!.playerName, 'Amine');
        expect(result!.targetScore, 31);
        expect(result!.turnTimeoutSeconds, 45);
        expect(result!.aiDifficulty, GameConstants.aiHard);
        expect(result!.playerCount, 4);
        expect(result!.isTeamMode, isTrue);
      },
    );

    testWidgets(
      'adapts live between Red and White themes with zero overflow across viewports',
      (tester) async {
        final themeProvider = ThemeProvider();
        final appSettings = AppSettingsProvider();

        for (final size in const [
          Size(640, 360),
          Size(853, 394),
          Size(1024, 768),
        ]) {
          await tester.binding.setSurfaceSize(size);
          await tester.pumpWidget(
            MultiProvider(
              providers: [
                ChangeNotifierProvider<ThemeProvider>.value(
                    value: themeProvider),
                ChangeNotifierProvider<AppSettingsProvider>.value(
                  value: appSettings,
                ),
              ],
              child: const MaterialApp(
                locale: Locale('fr'),
                supportedLocales: AppLocalizationConfig.supportedLocales,
                localizationsDelegates:
                    AppLocalizationConfig.localizationsDelegates,
                home: Scaffold(body: GameSetupDialog()),
              ),
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);

          await themeProvider.toggleTheme();
          await tester.pump();
          expect(tester.takeException(), isNull);
          await themeProvider.toggleTheme();
        }
        await tester.binding.setSurfaceSize(null);
      },
    );
  });

  group('HomePage responsive layout & edge-to-edge safety', () {
    testWidgets(
      'renders without overflow on compact and wide landscape screens',
      (tester) async {
        final themeProvider = ThemeProvider();
        final profileService = ProfileService(
          fetchProfile: (_) async => null,
          updateProfile: (_, __) async {},
        );
        final localeProvider = LocaleProvider(
          fetchRemoteLocale: (_) async => null,
          saveRemoteLocale: (_, __) async {},
        );
        final statsService = StatisticsService(
          remoteFetchResults: (_) async => const [],
          remoteSyncOffline: (_) async {},
        );
        final walletProvider = WalletProvider(
          gateway: _TestWalletGateway(),
          enableRealtime: false,
        );
        final socialProvider = SocialProvider(
          gateway: _TestSocialGateway(),
          enableRealtime: false,
        );

        for (final size in const [Size(640, 360), Size(844, 390)]) {
          await tester.binding.setSurfaceSize(size);
          await tester.pumpWidget(
            MultiProvider(
              providers: [
                ChangeNotifierProvider<ThemeProvider>.value(
                    value: themeProvider),
                ChangeNotifierProvider<ProfileService>.value(
                  value: profileService,
                ),
                ChangeNotifierProvider<LocaleProvider>.value(
                  value: localeProvider,
                ),
                ChangeNotifierProvider<StatisticsService>.value(
                  value: statsService,
                ),
                ChangeNotifierProvider<WalletProvider>.value(
                  value: walletProvider,
                ),
                ChangeNotifierProvider<SocialProvider>.value(
                  value: socialProvider,
                ),
              ],
              child: const MaterialApp(
                locale: Locale('fr'),
                supportedLocales: AppLocalizationConfig.supportedLocales,
                localizationsDelegates:
                    AppLocalizationConfig.localizationsDelegates,
                home: ChkobaHomePage(),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 200));

          expect(tester.takeException(), isNull);
          expect(find.text('Partie Rapide'), findsOneWidget);
        }

        await tester.binding.setSurfaceSize(null);
      },
    );
  });

  group('SplashPage pre-rotation & landscape overflow safety', () {
    testWidgets(
      'renders without overflow in transient portrait (393.8x786.2) and compact landscape',
      (tester) async {
        final themeProvider = ThemeProvider();

        for (final size in const [Size(393.8, 786.2), Size(640, 360)]) {
          await tester.binding.setSurfaceSize(size);
          await tester.pumpWidget(
            ChangeNotifierProvider<ThemeProvider>.value(
              value: themeProvider,
              child: const MaterialApp(
                locale: Locale('fr'),
                supportedLocales: AppLocalizationConfig.supportedLocales,
                localizationsDelegates:
                    AppLocalizationConfig.localizationsDelegates,
                home: SplashPage(enableNavigation: false),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 200));
          expect(tester.takeException(), isNull);
        }

        await tester.binding.setSurfaceSize(null);
      },
    );
  });
}
