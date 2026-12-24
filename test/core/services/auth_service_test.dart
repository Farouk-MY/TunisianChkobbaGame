import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:chkobba_tn/core/localization/app_localization_config.dart';
import 'package:chkobba_tn/core/localization/locale_provider.dart';
import 'package:chkobba_tn/core/services/audio_service.dart';
import 'package:chkobba_tn/core/services/auth_service.dart';
import 'package:chkobba_tn/core/services/profile_service.dart';
import 'package:chkobba_tn/core/theme/theme_provider.dart';
import 'package:chkobba_tn/features/settings/presentation/pages/settings_page.dart';

class _FakeGoogleSignInGateway implements GoogleSignInGateway {
  Future<GoogleSignInCredentials?> Function()? onSignIn;
  int signInCalls = 0;
  int signOutCalls = 0;

  @override
  Future<GoogleSignInCredentials?> signIn() async {
    signInCalls++;
    if (onSignIn != null) return onSignIn!();
    return null;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
  }
}

class _FakeSupabaseAuthGateway implements SupabaseAuthGateway {
  final StreamController<AuthState> _authController =
      StreamController<AuthState>.broadcast();

  User? _currentUser;
  int googleExchangeCalls = 0;
  int signOutCalls = 0;
  final Map<String, Map<String, dynamic>> profiles = {};
  Future<AuthResponse> Function(String idToken, String? accessToken)?
      onGoogleExchange;

  @override
  User? get currentUser => _currentUser;

  @override
  Stream<AuthState> get onAuthStateChange => _authController.stream;

  @override
  Future<AuthResponse> signInAnonymously() async {
    final user = _makeUser(id: 'guest-1', isAnonymous: true);
    _currentUser = user;
    return AuthResponse(user: user);
  }

  @override
  Future<AuthResponse> signInWithPassword({
    required String email,
    required String password,
  }) async {
    final user = _makeUser(id: 'email-1', email: email);
    _currentUser = user;
    return AuthResponse(user: user);
  }

  @override
  Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final user = _makeUser(id: 'signup-1', email: email);
    _currentUser = user;
    return AuthResponse(user: user);
  }

  @override
  Future<AuthResponse> signInWithGoogleTokens({
    required String idToken,
    String? accessToken,
  }) async {
    googleExchangeCalls++;
    if (onGoogleExchange != null) {
      return onGoogleExchange!(idToken, accessToken);
    }
    final user = _makeUser(id: 'google-user-1', email: 'player@example.com');
    _currentUser = user;
    return AuthResponse(user: user);
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    _currentUser = null;
  }

  @override
  Future<void> updateUserDisplayName(String newName) async {}

  @override
  Future<Map<String, dynamic>?> fetchProfile(String userId) async {
    return profiles[userId];
  }

  @override
  Future<void> upsertProfile(Map<String, dynamic> profileData) async {
    final id = profileData['id'] as String;
    final existing = profiles[id] ?? <String, dynamic>{};
    profiles[id] = {
      ...existing,
      ...profileData,
      'elo_rating': existing['elo_rating'] ?? 1000,
      'games_played': existing['games_played'] ?? 0,
      'games_won': existing['games_won'] ?? 0,
      'total_chkobbas': existing['total_chkobbas'] ?? 0,
    };
  }

  @override
  Future<void> updateProfileFields(
    String userId,
    Map<String, dynamic> fields,
  ) async {
    final existing = profiles[userId] ?? <String, dynamic>{};
    profiles[userId] = {...existing, ...fields};
  }

  Future<void> dispose() => _authController.close();
}

User _makeUser({
  required String id,
  String? email,
  bool isAnonymous = false,
}) {
  return User(
    id: id,
    appMetadata: <String, dynamic>{
      'provider': isAnonymous ? 'anonymous' : 'google',
    },
    userMetadata: const <String, dynamic>{},
    aud: 'authenticated',
    createdAt: '2026-01-01T00:00:00.000Z',
    email: email,
    isAnonymous: isAnonymous,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AuthService Google Sign-In diagnostics & recovery', () {
    test(
        'successful Google token exchange updates user & profile and signOut clears both gateways',
        () async {
      final google = _FakeGoogleSignInGateway()
        ..onSignIn = () async => const GoogleSignInCredentials(
              idToken: 'header.payload.signature',
              accessToken: 'ya29.access-token',
              email: 'farouk@example.com',
              displayName: 'Farouk',
              photoUrl: 'https://example.com/avatar.png',
            );
      final supabase = _FakeSupabaseAuthGateway();
      final auth = AuthService(
        googleSignInGateway: google,
        supabaseGateway: supabase,
      );

      final response = await auth.signInWithGoogle();
      expect(response.user?.id, 'google-user-1');
      expect(auth.isAuthenticated, isTrue);
      expect(auth.isAnonymous, isFalse);
      expect(auth.displayName, 'Farouk');
      expect(auth.isGoogleSignInInProgress, isFalse);
      expect(supabase.googleExchangeCalls, 1);

      await auth.signOut();
      expect(google.signOutCalls, 1);
      expect(supabase.signOutCalls, 1);
      expect(auth.isAuthenticated, isFalse);

      auth.dispose();
      await supabase.dispose();
    });

    test(
        'user cancel resets loading state and maps cleanly without Play Services config error',
        () async {
      final google = _FakeGoogleSignInGateway()..onSignIn = () async => null;
      final supabase = _FakeSupabaseAuthGateway();
      final auth = AuthService(
        googleSignInGateway: google,
        supabaseGateway: supabase,
      );

      await expectLater(
        auth.signInWithGoogle(),
        throwsA(
          isA<GoogleAuthException>()
              .having((e) => e.type, 'type', GoogleAuthFailureType.cancelled),
        ),
      );
      expect(auth.isGoogleSignInInProgress, isFalse);
      expect(supabase.googleExchangeCalls, 0);

      // Play Services cancel platform exception
      google.onSignIn = () async => throw PlatformException(
            code: 'sign_in_canceled',
            message: 'User cancelled',
          );
      await expectLater(
        auth.signInWithGoogle(),
        throwsA(
          isA<GoogleAuthException>()
              .having((e) => e.type, 'type', GoogleAuthFailureType.cancelled),
        ),
      );

      auth.dispose();
      await supabase.dispose();
    });

    test(
        'maps Play Services ApiException 10 to developerConfig with actionable SHA-1 hint',
        () async {
      final google = _FakeGoogleSignInGateway()
        ..onSignIn = () async => throw PlatformException(
              code: 'sign_in_failed',
              message: 'com.google.android.gms.common.api.ApiException: 10: ',
            );
      final supabase = _FakeSupabaseAuthGateway();
      final auth = AuthService(
        googleSignInGateway: google,
        supabaseGateway: supabase,
      );

      await expectLater(
        auth.signInWithGoogle(),
        throwsA(
          isA<GoogleAuthException>()
              .having(
                  (e) => e.type, 'type', GoogleAuthFailureType.developerConfig)
              .having((e) => e.diagnosticCode, 'diagnosticCode',
                  'ApiException: 10'),
        ),
      );
      expect(auth.isGoogleSignInInProgress, isFalse);

      auth.dispose();
      await supabase.dispose();
    });

    test(
        'missing ID token, Supabase failure, and concurrent tap guard behave safely',
        () async {
      final google = _FakeGoogleSignInGateway()
        ..onSignIn = () async => const GoogleSignInCredentials(
              idToken: null,
              accessToken: 'only-access-token',
              email: 'x@example.com',
            );
      final supabase = _FakeSupabaseAuthGateway();
      final auth = AuthService(
        googleSignInGateway: google,
        supabaseGateway: supabase,
      );

      await expectLater(
        auth.signInWithGoogle(),
        throwsA(
          isA<GoogleAuthException>().having(
              (e) => e.type, 'type', GoogleAuthFailureType.missingToken),
        ),
      );

      // Supabase token exchange fails cleanly
      google.onSignIn = () async => const GoogleSignInCredentials(
            idToken: 'valid-id-token',
            accessToken: 'valid-access',
          );
      supabase.onGoogleExchange =
          (_, __) async => throw const AuthException('Invalid Google ID token');

      await expectLater(
        auth.signInWithGoogle(),
        throwsA(
          isA<GoogleAuthException>().having(
            (e) => e.type,
            'type',
            GoogleAuthFailureType.networkOrSupabase,
          ),
        ),
      );
      expect(auth.isGoogleSignInInProgress, isFalse);

      // Duplicate concurrent tap guard
      final pending = Completer<GoogleSignInCredentials?>();
      google.onSignIn = () => pending.future;
      supabase.onGoogleExchange = null;

      final firstCall = auth.signInWithGoogle();
      expect(auth.isGoogleSignInInProgress, isTrue);

      await expectLater(
        auth.signInWithGoogle(),
        throwsA(
          isA<GoogleAuthException>().having(
            (e) => e.type,
            'type',
            GoogleAuthFailureType.alreadyInProgress,
          ),
        ),
      );
      expect(google.signInCalls, 3); // no extra native signIn invoked

      pending.complete(null);
      await expectLater(firstCall, throwsA(isA<GoogleAuthException>()));
      expect(auth.isGoogleSignInInProgress, isFalse);

      auth.dispose();
      await supabase.dispose();
    });
  });

  group('ProfileService per-user cache isolation & stale refresh guard', () {
    test(
        'switching userIds isolates SharedPreferences cache and ignores stale Supabase fetches',
        () async {
      SharedPreferences.setMockInitialValues({});
      final guestFetchCompleter = Completer<Map<String, dynamic>?>();

      final profileService = ProfileService(
        fetchProfile: (userId) async {
          if (userId == 'guest-1') {
            return guestFetchCompleter.future;
          }
          if (userId == 'google-1') {
            return {
              'display_name': 'Amine Google',
              'elo_rating': 1280,
              'games_played': 12,
              'games_won': 9,
              'total_chkobbas': 4,
              'gender': 'male',
            };
          }
          return null;
        },
        updateProfile: (_, __) async {},
      );

      // Start guest load (Supabase fetch held pending)
      final guestFuture = profileService.load('guest-1');
      await Future<void>.delayed(Duration.zero);
      expect(profileService.loadedUserId, 'guest-1');
      expect(profileService.displayName, 'Joueur');

      // User logs into Google before guest fetch completes
      await profileService.load('google-1');
      expect(profileService.loadedUserId, 'google-1');
      expect(profileService.displayName, 'Amine Google');
      expect(profileService.eloRating, 1280);

      // Late guest fetch must NOT overwrite Google user profile!
      guestFetchCompleter.complete({
        'display_name': 'Invité Stale',
        'elo_rating': 950,
      });
      await guestFuture;

      expect(profileService.loadedUserId, 'google-1');
      expect(profileService.displayName, 'Amine Google');
      expect(profileService.eloRating, 1280);

      await profileService.clear();
      expect(profileService.loadedUserId, isNull);
      expect(profileService.loaded, isFalse);
      expect(profileService.displayName, 'Joueur');
    });
  });

  group('SettingsPage audio volume & voice controls', () {
    testWidgets(
      'displays music volume slider and male/female voice selector without overflow on 853x394 landscape',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        await tester.binding.setSurfaceSize(const Size(853, 394));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final google = _FakeGoogleSignInGateway();
        final supabase = _FakeSupabaseAuthGateway();
        final auth = AuthService(
          googleSignInGateway: google,
          supabaseGateway: supabase,
        );
        final profileService = ProfileService(
          fetchProfile: (_) async => null,
          updateProfile: (_, __) async {},
        );
        final theme = ThemeProvider();
        final localeProvider = LocaleProvider(
          fetchRemoteLocale: (_) async => null,
          saveRemoteLocale: (_, __) async {},
        );

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<ThemeProvider>.value(value: theme),
              ChangeNotifierProvider<AuthService>.value(value: auth),
              ChangeNotifierProvider<ProfileService>.value(
                  value: profileService),
              ChangeNotifierProvider<LocaleProvider>.value(
                  value: localeProvider),
            ],
            child: const MaterialApp(
              locale: Locale('fr'),
              supportedLocales: AppLocalizationConfig.supportedLocales,
              localizationsDelegates:
                  AppLocalizationConfig.localizationsDelegates,
              home: SettingsPage(),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        expect(
          find.byKey(const ValueKey('slider_Volume musique')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('voice_male_chip')), findsOneWidget);
        expect(find.byKey(const ValueKey('voice_female_chip')), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('voice_female_chip')));
        await tester.pump();
        expect(AudioService().voiceGender, 'female');
        expect(tester.takeException(), isNull);

        auth.dispose();
        await supabase.dispose();
      },
    );
  });
}
