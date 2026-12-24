import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:chkobba_tn/core/localization/app_directionality.dart';
import 'package:chkobba_tn/core/localization/app_localization_config.dart';
import 'package:chkobba_tn/core/localization/locale_provider.dart';
import 'package:chkobba_tn/core/services/auth_service.dart';
import 'package:chkobba_tn/core/services/profile_service.dart';
import 'package:chkobba_tn/core/theme/theme_provider.dart';
import 'package:chkobba_tn/features/auth/presentation/pages/login_page.dart';
import 'package:chkobba_tn/features/game/domain/entities/card.dart'
    as game_card;
import 'package:chkobba_tn/features/game/presentation/widgets/playing_card_widget.dart';
import 'package:chkobba_tn/features/home/presentation/pages/home_page.dart';
import 'package:chkobba_tn/features/settings/presentation/pages/settings_page.dart';

class _NoopGoogleGateway implements GoogleSignInGateway {
  @override
  Future<GoogleSignInCredentials?> signIn() async => null;

  @override
  Future<void> signOut() async {}
}

class _NoopSupabaseAuthGateway implements SupabaseAuthGateway {
  @override
  User? get currentUser => null;

  @override
  Stream<AuthState> get onAuthStateChange => const Stream<AuthState>.empty();

  @override
  Future<AuthResponse> signInAnonymously() => throw UnimplementedError();

  @override
  Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
    required String displayName,
  }) =>
      throw UnimplementedError();

  @override
  Future<AuthResponse> signInWithPassword({
    required String email,
    required String password,
  }) =>
      throw UnimplementedError();

  @override
  Future<AuthResponse> signInWithGoogleTokens({
    required String idToken,
    String? accessToken,
  }) =>
      throw UnimplementedError();

  @override
  Future<void> signOut() async {}

  @override
  Future<void> updateUserDisplayName(String newName) async {}

  @override
  Future<Map<String, dynamic>?> fetchProfile(String userId) async => null;

  @override
  Future<void> upsertProfile(Map<String, dynamic> profileData) async {}

  @override
  Future<void> updateProfileFields(
    String userId,
    Map<String, dynamic> fields,
  ) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Localized SettingsPage switching & layout safety', () {
    testWidgets(
      'switches instantaneously between fr, en, and aeb RTL in both Red and White themes without overflow',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(853, 394));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final themeProvider = ThemeProvider();
        final localeProvider = LocaleProvider(
          fetchRemoteLocale: (_) async => null,
          saveRemoteLocale: (_, __) async {},
        );
        final auth = AuthService(
          googleSignInGateway: _NoopGoogleGateway(),
          supabaseGateway: _NoopSupabaseAuthGateway(),
        );
        final profileService = ProfileService(
          fetchProfile: (_) async => null,
          updateProfile: (_, __) async {},
        );

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
              ChangeNotifierProvider<LocaleProvider>.value(
                  value: localeProvider),
              ChangeNotifierProvider<AuthService>.value(value: auth),
              ChangeNotifierProvider<ProfileService>.value(
                  value: profileService),
            ],
            child: Consumer2<ThemeProvider, LocaleProvider>(
              builder: (context, tp, lp, _) => MaterialApp(
                locale: lp.locale,
                supportedLocales: AppLocalizationConfig.supportedLocales,
                localizationsDelegates:
                    AppLocalizationConfig.localizationsDelegates,
                theme: tp.currentTheme,
                builder: (ctx, child) => Directionality(
                  textDirection:
                      AppDirectionalityPolicy.textDirectionFor(lp.locale),
                  child: child!,
                ),
                home: const SettingsPage(),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('Paramètres'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Switch immediately to English (LTR)
        await tester
            .ensureVisible(find.byKey(const ValueKey('locale_chip_en')));
        await tester.tap(find.byKey(const ValueKey('locale_chip_en')));
        await tester.pumpAndSettle();

        expect(find.text('Settings'), findsOneWidget);
        expect(
          Directionality.of(tester.element(find.byType(SettingsPage))),
          TextDirection.ltr,
        );
        expect(tester.takeException(), isNull);

        // Switch immediately to Tunisian Derja (aeb -> RTL)
        await tester
            .ensureVisible(find.byKey(const ValueKey('locale_chip_aeb')));
        await tester.tap(find.byKey(const ValueKey('locale_chip_aeb')));
        await tester.pumpAndSettle();

        expect(find.text('الإعدادات'), findsOneWidget);
        expect(
          Directionality.of(tester.element(find.byType(SettingsPage))),
          TextDirection.rtl,
        );
        expect(tester.takeException(), isNull);

        // Toggle White theme while remaining in aeb RTL
        await themeProvider.toggleTheme();
        await tester.pumpAndSettle();
        expect(find.text('أبيض سامبل'), findsOneWidget);
        expect(tester.takeException(), isNull);

        auth.dispose();
      },
    );
  });

  group('HomePage & LoginPage across en / fr / aeb and Red / White themes', () {
    testWidgets(
        'HomePage renders cleanly in all three locales and enforces RTL on aeb',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(640, 360));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final themeProvider = ThemeProvider();
      final localeProvider = LocaleProvider(
        fetchRemoteLocale: (_) async => null,
        saveRemoteLocale: (_, __) async {},
      );
      final profileService = ProfileService(
        fetchProfile: (_) async => null,
        updateProfile: (_, __) async {},
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
            ChangeNotifierProvider<LocaleProvider>.value(value: localeProvider),
            ChangeNotifierProvider<ProfileService>.value(value: profileService),
          ],
          child: Consumer2<ThemeProvider, LocaleProvider>(
            builder: (context, tp, lp, _) => MaterialApp(
              locale: lp.locale,
              supportedLocales: AppLocalizationConfig.supportedLocales,
              localizationsDelegates:
                  AppLocalizationConfig.localizationsDelegates,
              theme: tp.currentTheme,
              builder: (ctx, child) => Directionality(
                textDirection:
                    AppDirectionalityPolicy.textDirectionFor(lp.locale),
                child: child!,
              ),
              home: const ChkobaHomePage(),
            ),
          ),
        ),
      );

      // French
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Partie Rapide'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // English
      await localeProvider.setLocaleByCode('en');
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Quick Match'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Tunisian Derja RTL
      await localeProvider.setLocaleByCode('aeb');
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('طرح سريع'), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.byType(ChkobaHomePage))),
        TextDirection.rtl,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'LoginPage renders cleanly in aeb RTL and keeps LtrProtectedText ordered LTR',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(853, 394));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final themeProvider = ThemeProvider();
      final localeProvider = LocaleProvider(
        initialLocale: const Locale('aeb'),
        fetchRemoteLocale: (_) async => null,
        saveRemoteLocale: (_, __) async {},
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
            ChangeNotifierProvider<LocaleProvider>.value(value: localeProvider),
          ],
          child: MaterialApp(
            locale: localeProvider.locale,
            supportedLocales: AppLocalizationConfig.supportedLocales,
            localizationsDelegates:
                AppLocalizationConfig.localizationsDelegates,
            builder: (ctx, child) => Directionality(
              textDirection: AppDirectionalityPolicy.textDirectionFor(
                localeProvider.locale,
              ),
              child: child!,
            ),
            home: Column(
              children: [
                const LtrProtectedText('CHK-7F9A'),
                const Expanded(child: LoginPage()),
                PlayingCardWidget(
                  card: game_card.Card.fromRankAndSuit(13, 'diamonds'),
                  width: 60,
                  height: 90,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('كمّل كضيف'), findsOneWidget);
      expect(find.text('RAY'), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.text('CHK-7F9A'))),
        TextDirection.ltr,
      );
      expect(
        Directionality.of(tester.element(find.byType(LoginPage))),
        TextDirection.rtl,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
