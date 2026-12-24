import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/supabase_service.dart';
import 'app_directionality.dart';
import 'app_localization_config.dart';

typedef LocaleRemoteFetchFn = Future<String?> Function(String userId);
typedef LocaleRemoteSaveFn = Future<void> Function(
  String userId,
  String localeCode,
);
typedef PrefsFactoryFn = Future<SharedPreferences> Function();

/// Persistent, account-scoped locale state supporting `en`, `fr`, and `aeb`
/// (Tunisian Derja RTL).
///
/// - Authenticated non-guest users own their preference under
///   `app_locale_user_<userId>` and synchronize with `profiles.preferred_locale`
///   when available on the backend.
/// - Guests (unauthenticated or Supabase anonymous sessions) store their
///   selection strictly locally under `app_locale_guest`.
/// - Account switching never leaks one user's language into another user's or
///   guest session, and signing out preserves saved account preferences.
class LocaleProvider extends ChangeNotifier {
  static const String guestPrefsKey = 'app_locale_guest';

  static String userPrefsKey(String userId) => 'app_locale_user_$userId';

  static const Locale defaultLocale = AppLocalizationConfig.defaultLocale;
  static const List<Locale> supportedLocales =
      AppLocalizationConfig.supportedLocales;

  LocaleProvider({
    Locale? initialLocale,
    PrefsFactoryFn? prefsFactory,
    LocaleRemoteFetchFn? fetchRemoteLocale,
    LocaleRemoteSaveFn? saveRemoteLocale,
  })  : _locale = AppLocalizationConfig.isSupportedCode(
          initialLocale?.languageCode,
        )
            ? Locale(initialLocale!.languageCode)
            : defaultLocale,
        _prefsFactory = prefsFactory ?? SharedPreferences.getInstance,
        _fetchRemoteLocale = fetchRemoteLocale ?? _defaultFetchRemoteLocale,
        _saveRemoteLocale = saveRemoteLocale ?? _defaultSaveRemoteLocale;

  final PrefsFactoryFn _prefsFactory;
  final LocaleRemoteFetchFn _fetchRemoteLocale;
  final LocaleRemoteSaveFn _saveRemoteLocale;

  Locale _locale;
  String? _authenticatedUserId;
  bool _hasInitialized = false;
  int _syncEpoch = 0;
  String? _lastRemoteSyncError;

  Locale get locale => _locale;
  String get languageCode => _locale.languageCode;
  bool get isRtl => AppDirectionalityPolicy.isRtl(_locale);
  TextDirection get textDirection =>
      AppDirectionalityPolicy.textDirectionFor(_locale);

  /// Active identity scope key (`userId` when authenticated & non-anonymous,
  /// otherwise `null` for local guest scope).
  String? get authenticatedUserId => _authenticatedUserId;

  bool get isInitialized => _hasInitialized;
  String? get lastRemoteSyncError => _lastRemoteSyncError;

  static Future<String?> _defaultFetchRemoteLocale(String userId) async {
    final row = await SupabaseService.client
        .from('profiles')
        .select('preferred_locale')
        .eq('id', userId)
        .maybeSingle();
    return row?['preferred_locale'] as String?;
  }

  static Future<void> _defaultSaveRemoteLocale(
    String userId,
    String localeCode,
  ) async {
    await SupabaseService.client
        .from('profiles')
        .update({'preferred_locale': localeCode}).eq('id', userId);
  }

  String _activePrefsKey(String? authUserId) =>
      authUserId != null ? userPrefsKey(authUserId) : guestPrefsKey;

  /// Initialize local guest preference at app startup before auth state resolves.
  Future<void> initialize() async {
    if (_hasInitialized) return;
    await syncWithAccount(userId: null, isAnonymous: true, forceReload: true);
  }

  /// Synchronize locale state with the current auth session.
  ///
  /// Passing [isAnonymous] = `true` or [userId] = `null` treats the session as
  /// local Guest mode so guests never inherit or overwrite an authenticated
  /// user's saved locale.
  Future<void> syncWithAccount({
    required String? userId,
    required bool isAnonymous,
    bool forceReload = false,
  }) async {
    final String? effectiveUserId =
        (userId != null && userId.isNotEmpty && !isAnonymous) ? userId : null;

    if (!forceReload &&
        _hasInitialized &&
        _authenticatedUserId == effectiveUserId) {
      return;
    }

    final int epoch = ++_syncEpoch;
    final bool ownerChanged = _authenticatedUserId != effectiveUserId;
    _authenticatedUserId = effectiveUserId;
    _lastRemoteSyncError = null;

    if (ownerChanged) {
      _locale = defaultLocale;
    }

    final prefs = await _prefsFactory();
    if (epoch != _syncEpoch) return;

    final key = _activePrefsKey(effectiveUserId);
    final savedLocal = prefs.getString(key);
    final hasLocalOverride = AppLocalizationConfig.isSupportedCode(savedLocal);
    if (hasLocalOverride) {
      _locale = Locale(savedLocal!);
    } else {
      _locale = defaultLocale;
    }

    _hasInitialized = true;
    notifyListeners();

    // Authenticated non-guest users sync with Supabase `profiles.preferred_locale`.
    if (effectiveUserId != null) {
      try {
        final remoteCode = await _fetchRemoteLocale(effectiveUserId);
        if (epoch != _syncEpoch) return;

        if (!hasLocalOverride &&
            AppLocalizationConfig.isSupportedCode(remoteCode)) {
          _locale = Locale(remoteCode!);
          await prefs.setString(key, _locale.languageCode);
          if (epoch != _syncEpoch) return;
          notifyListeners();
        }
      } catch (e) {
        if (epoch != _syncEpoch) return;
        _lastRemoteSyncError = e.toString();
        debugPrint('[LocaleProvider] Remote locale fetch skipped/failed: $e');
      }
    }
  }

  /// Change locale immediately, persist under the current scope (`guest` or
  /// `user_<id>`), and sync remotely when signed in as a non-guest account.
  Future<void> setLocale(Locale newLocale) async {
    if (!AppLocalizationConfig.isSupportedCode(newLocale.languageCode)) {
      throw ArgumentError.value(
        newLocale.languageCode,
        'newLocale',
        'Unsupported locale. Expected one of en, fr, aeb.',
      );
    }

    final normalized = Locale(newLocale.languageCode);
    final scopedUserId = _authenticatedUserId;
    final epoch = ++_syncEpoch;
    _lastRemoteSyncError = null;

    _locale = normalized;
    _hasInitialized = true;
    notifyListeners();

    final prefs = await _prefsFactory();
    if (epoch != _syncEpoch || _authenticatedUserId != scopedUserId) return;
    await prefs.setString(
        _activePrefsKey(scopedUserId), normalized.languageCode);

    if (scopedUserId != null) {
      try {
        await _saveRemoteLocale(scopedUserId, normalized.languageCode);
      } catch (e) {
        if (epoch != _syncEpoch || _authenticatedUserId != scopedUserId) {
          return;
        }
        _lastRemoteSyncError = e.toString();
        debugPrint('[LocaleProvider] Remote locale save failed: $e');
        notifyListeners();
      }
    }
  }

  Future<void> setLocaleByCode(String languageCode) =>
      setLocale(Locale(languageCode));
}
