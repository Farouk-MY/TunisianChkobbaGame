import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:chkobba_tn/core/localization/aeb_material_localizations.dart';
import 'package:chkobba_tn/core/localization/app_directionality.dart';
import 'package:chkobba_tn/core/localization/locale_provider.dart';
import 'package:chkobba_tn/l10n/generated/app_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('ARB completeness, placeholders, and authentic Derja checks', () {
    Map<String, dynamic> loadArb(String name) {
      final file = File('lib/l10n/$name');
      expect(file.existsSync(), isTrue, reason: 'Missing ARB file $name');
      return jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    }

    Set<String> extractPlaceholders(String value) {
      final matches = RegExp(r'\{([a-zA-Z0-9_]+)\}').allMatches(value);
      return {for (final m in matches) m.group(1)!};
    }

    test(
        'all three ARB files share identical keys, non-empty values, and matching placeholders',
        () {
      final en = loadArb('app_en.arb');
      final fr = loadArb('app_fr.arb');
      final aeb = loadArb('app_aeb.arb');

      final enKeys = en.keys.where((k) => !k.startsWith('@')).toSet();
      final frKeys = fr.keys.where((k) => !k.startsWith('@')).toSet();
      final aebKeys = aeb.keys.where((k) => !k.startsWith('@')).toSet();

      expect(frKeys, equals(enKeys),
          reason: 'app_fr.arb keys diverged from en');
      expect(aebKeys, equals(enKeys),
          reason: 'app_aeb.arb keys diverged from en');

      for (final key in enKeys) {
        final enVal = en[key] as String;
        final frVal = fr[key] as String;
        final aebVal = aeb[key] as String;

        expect(enVal.trim(), isNotEmpty, reason: 'Empty en value for $key');
        expect(frVal.trim(), isNotEmpty, reason: 'Empty fr value for $key');
        expect(aebVal.trim(), isNotEmpty, reason: 'Empty aeb value for $key');

        final expectedPlaceholders = extractPlaceholders(enVal);
        expect(extractPlaceholders(frVal), equals(expectedPlaceholders),
            reason: 'Placeholder mismatch in app_fr.arb for $key');
        expect(extractPlaceholders(aebVal), equals(expectedPlaceholders),
            reason: 'Placeholder mismatch in app_aeb.arb for $key');
      }
    });

    test('aeb lookup contains authentic Tunisian Derja terms', () {
      final aeb = lookupAppLocalizations(const Locale('aeb'));
      final en = lookupAppLocalizations(const Locale('en'));
      final fr = lookupAppLocalizations(const Locale('fr'));

      expect(en.appTitle, 'Tunisian Chkobba');
      expect(fr.appTitle, 'Chkobba Tunisienne');
      expect(aeb.appTitle, 'شكبة التونسية');

      expect(aeb.loginContinueGuest, 'كمّل كضيف');
      expect(aeb.termMatch, 'طرح');
      expect(aeb.termCards, 'الكارطة');
      expect(aeb.termBermila, 'البرميلة');
      expect(aeb.termElHaya, contains('الحيّة'));
      expect(aeb.termWallet, 'البزطام');
      expect(aeb.languageNameAeb, 'تونسي');
    });
  });

  group('aeb Framework delegates and directionality policy', () {
    test(
        'explicit directionality assigns RTL strictly to aeb/ar and LTR to en/fr',
        () {
      expect(AppDirectionalityPolicy.isRtl(const Locale('en')), isFalse);
      expect(AppDirectionalityPolicy.isRtl(const Locale('fr')), isFalse);
      expect(AppDirectionalityPolicy.isRtl(const Locale('aeb')), isTrue);
      expect(AppDirectionalityPolicy.isRtl(const Locale('ar')), isTrue);

      expect(
        AppDirectionalityPolicy.textDirectionFor(const Locale('en')),
        TextDirection.ltr,
      );
      expect(
        AppDirectionalityPolicy.textDirectionFor(const Locale('fr')),
        TextDirection.ltr,
      );
      expect(
        AppDirectionalityPolicy.textDirectionFor(const Locale('aeb')),
        TextDirection.rtl,
      );
    });

    test('custom aeb Material, Cupertino, and Widgets delegates load cleanly',
        () async {
      const aebLocale = Locale('aeb');
      expect(
        AebMaterialLocalizationsDelegate.delegate.isSupported(aebLocale),
        isTrue,
      );
      expect(
        AebCupertinoLocalizationsDelegate.delegate.isSupported(aebLocale),
        isTrue,
      );
      expect(
        AebWidgetsLocalizationsDelegate.delegate.isSupported(aebLocale),
        isTrue,
      );
      expect(
        AebMaterialLocalizationsDelegate.delegate
            .isSupported(const Locale('fr')),
        isFalse,
      );

      final mat =
          await AebMaterialLocalizationsDelegate.delegate.load(aebLocale);
      final cup =
          await AebCupertinoLocalizationsDelegate.delegate.load(aebLocale);
      final wid =
          await AebWidgetsLocalizationsDelegate.delegate.load(aebLocale);

      expect(mat.okButtonLabel, isNotEmpty);
      expect(cup.todayLabel, isNotEmpty);
      expect(wid.textDirection, TextDirection.rtl);
    });
  });

  group('LocaleProvider persistence, guest isolation, and account switching',
      () {
    test(
        'persists guest locale across restarts and never calls remote sync for anonymous guest',
        () async {
      var remoteFetchCount = 0;
      var remoteSaveCount = 0;

      final first = LocaleProvider(
        fetchRemoteLocale: (_) async {
          remoteFetchCount++;
          return 'en';
        },
        saveRemoteLocale: (_, __) async {
          remoteSaveCount++;
        },
      );

      await first.initialize();
      expect(first.locale, const Locale('fr'));

      // Switch to anonymous guest Supabase session & pick Tunisian aeb
      await first.syncWithAccount(userId: 'anon-1', isAnonymous: true);
      await first.setLocale(const Locale('aeb'));

      expect(first.locale, const Locale('aeb'));
      expect(first.isRtl, isTrue);
      expect(remoteFetchCount, 0);
      expect(remoteSaveCount, 0);

      // Re-instantiate provider simulating app restart
      final restarted = LocaleProvider(
        fetchRemoteLocale: (_) async => 'en',
        saveRemoteLocale: (_, __) async {},
      );
      await restarted.initialize();
      expect(restarted.locale, const Locale('aeb'));
      expect(restarted.isRtl, isTrue);
    });

    test(
        'isolates Account A, Account B, and Guest preferences cleanly across sign-in/out',
        () async {
      final remoteStore = <String, String>{
        'user-a': 'aeb',
        'user-b': 'en',
      };

      final provider = LocaleProvider(
        fetchRemoteLocale: (uid) async => remoteStore[uid],
        saveRemoteLocale: (uid, code) async => remoteStore[uid] = code,
      );

      // Guest picks French locally
      await provider.syncWithAccount(userId: null, isAnonymous: true);
      await provider.setLocaleByCode('fr');
      expect(provider.languageCode, 'fr');

      // Account A logs in -> resolves 'aeb' from remote without leaking Guest's 'fr'
      await provider.syncWithAccount(userId: 'user-a', isAnonymous: false);
      expect(provider.languageCode, 'aeb');
      expect(provider.isRtl, isTrue);

      // Account B logs in -> resolves 'en' without inheriting Account A's 'aeb'
      await provider.syncWithAccount(userId: 'user-b', isAnonymous: false);
      expect(provider.languageCode, 'en');
      expect(provider.isRtl, isFalse);

      // User logs out back to Guest -> Guest still keeps 'fr' and A/B prefs remain intact
      await provider.syncWithAccount(userId: null, isAnonymous: true);
      expect(provider.languageCode, 'fr');

      // Returning to Account A restores 'aeb' immediately from local scoped cache
      await provider.syncWithAccount(userId: 'user-a', isAnonymous: false);
      expect(provider.languageCode, 'aeb');

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(LocaleProvider.userPrefsKey('user-a')), 'aeb');
      expect(prefs.getString(LocaleProvider.userPrefsKey('user-b')), 'en');
      expect(prefs.getString(LocaleProvider.guestPrefsKey), 'fr');
    });

    test('ignores late remote locale response after fast account switch',
        () async {
      final userAFetch = Completer<String?>();
      final provider = LocaleProvider(
        fetchRemoteLocale: (uid) =>
            uid == 'user-a' ? userAFetch.future : Future.value('en'),
        saveRemoteLocale: (_, __) async {},
      );

      final futureA =
          provider.syncWithAccount(userId: 'user-a', isAnonymous: false);
      await Future<void>.delayed(Duration.zero);

      await provider.syncWithAccount(userId: 'user-b', isAnonymous: false);
      expect(provider.languageCode, 'en');

      // Late A response completes with aeb — must NOT clobber active Account B session!
      userAFetch.complete('aeb');
      await futureA;
      expect(provider.authenticatedUserId, 'user-b');
      expect(provider.languageCode, 'en');
    });

    test(
        'preserves local choice and records error when remote column is unavailable',
        () async {
      final provider = LocaleProvider(
        fetchRemoteLocale: (_) async =>
            throw Exception('column preferred_locale does not exist'),
        saveRemoteLocale: (_, __) async => throw Exception('offline'),
      );

      await provider.syncWithAccount(
          userId: 'user-offline', isAnonymous: false);
      expect(provider.lastRemoteSyncError, isNotNull);

      await provider.setLocaleByCode('aeb');
      expect(provider.languageCode, 'aeb');
      expect(provider.lastRemoteSyncError, contains('offline'));

      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString(LocaleProvider.userPrefsKey('user-offline')),
        'aeb',
      );
    });
  });
}
