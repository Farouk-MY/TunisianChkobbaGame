// lib/core/services/profile_service.dart

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'supabase_service.dart';

typedef ProfileFetchFn = Future<Map<String, dynamic>?> Function(String userId);
typedef ProfileUpdateFn = Future<void> Function(
  String userId,
  Map<String, dynamic> fields,
);

/// Dual-layer profile cache:
///  1. SharedPreferences (instant cold-start reads, namespaced per userId)
///  2. Supabase `profiles` table (source of truth, refreshed asynchronously)
class ProfileService extends ChangeNotifier {
  ProfileService({
    ProfileFetchFn? fetchProfile,
    ProfileUpdateFn? updateProfile,
  })  : _fetchProfile = fetchProfile ?? _defaultFetchProfile,
        _updateProfile = updateProfile ?? _defaultUpdateProfile;

  static const _kName = 'profile_display_name';
  static const _kAvatar = 'profile_avatar_url';
  static const _kGender = 'profile_gender';
  static const _kElo = 'profile_elo';
  static const _kPlayed = 'profile_games_played';
  static const _kWon = 'profile_games_won';
  static const _kChkobbas = 'profile_total_chkobbas';

  final ProfileFetchFn _fetchProfile;
  final ProfileUpdateFn _updateProfile;

  /// Cached values (in-memory, backed by SharedPreferences)
  String displayName = 'Joueur';
  String? avatarUrl;
  String gender = 'male';
  int eloRating = 1000;
  int gamesPlayed = 0;
  int gamesWon = 0;
  int totalChkobbas = 0;

  bool _loaded = false;
  bool get loaded => _loaded;

  String? _loadedUserId;
  String? get loadedUserId => _loadedUserId;

  int _loadEpoch = 0;

  static Future<Map<String, dynamic>?> _defaultFetchProfile(
      String userId) async {
    return await SupabaseService.client
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();
  }

  static Future<void> _defaultUpdateProfile(
    String userId,
    Map<String, dynamic> fields,
  ) async {
    await SupabaseService.client
        .from('profiles')
        .update(fields)
        .eq('id', userId);
  }

  String _key(String base, String userId) => '${base}_$userId';

  void _resetMemoryToDefaults() {
    displayName = 'Joueur';
    avatarUrl = null;
    gender = 'male';
    eloRating = 1000;
    gamesPlayed = 0;
    gamesWon = 0;
    totalChkobbas = 0;
  }

  double get winRate =>
      gamesPlayed == 0 ? 0 : (gamesWon / gamesPlayed * 100);

  int get level => (gamesPlayed ~/ 5) + 1;

  String get initials {
    final parts = displayName.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return displayName.length >= 2
        ? displayName.substring(0, 2).toUpperCase()
        : displayName.isNotEmpty
            ? displayName[0].toUpperCase()
            : '?';
  }

  // ─── Load ──────────────────────────────────────────────────────────────────

  /// Load from SharedPreferences first (instant), then refresh from Supabase.
  Future<void> load(String userId, {bool forceRefresh = false}) async {
    if (!forceRefresh && _loaded && _loadedUserId == userId) {
      return;
    }

    final int requestEpoch = ++_loadEpoch;
    final bool userChanged = _loadedUserId != userId;
    _loadedUserId = userId;
    if (userChanged) {
      _resetMemoryToDefaults();
    }

    await _loadFromPrefs(userId);
    if (requestEpoch != _loadEpoch || _loadedUserId != userId) {
      return;
    }

    _loaded = true;
    notifyListeners();
    await _refreshFromSupabase(userId, requestEpoch);
  }

  Future<void> _loadFromPrefs(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    displayName = prefs.getString(_key(_kName, userId)) ?? 'Joueur';
    avatarUrl = prefs.getString(_key(_kAvatar, userId));
    gender = prefs.getString(_key(_kGender, userId)) ?? 'male';
    eloRating = prefs.getInt(_key(_kElo, userId)) ?? 1000;
    gamesPlayed = prefs.getInt(_key(_kPlayed, userId)) ?? 0;
    gamesWon = prefs.getInt(_key(_kWon, userId)) ?? 0;
    totalChkobbas = prefs.getInt(_key(_kChkobbas, userId)) ?? 0;
  }

  Future<void> _refreshFromSupabase(String userId, int requestEpoch) async {
    try {
      final data = await _fetchProfile(userId);
      if (requestEpoch != _loadEpoch || _loadedUserId != userId) {
        return;
      }

      if (data != null) {
        displayName = data['display_name'] as String? ?? displayName;
        avatarUrl = data['avatar_url'] as String? ?? avatarUrl;
        gender = data['gender'] as String? ?? gender;
        eloRating = data['elo_rating'] as int? ?? eloRating;
        gamesPlayed = data['games_played'] as int? ?? gamesPlayed;
        gamesWon = data['games_won'] as int? ?? gamesWon;
        totalChkobbas = data['total_chkobbas'] as int? ?? totalChkobbas;
        await _saveToPrefs(userId);
        if (requestEpoch != _loadEpoch || _loadedUserId != userId) {
          return;
        }
        notifyListeners();
      }
    } catch (e) {
      debugPrint('[ProfileService] Supabase refresh failed: $e');
    }
  }

  Future<void> _saveToPrefs(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    await Future.wait([
      prefs.setString(_key(_kName, userId), displayName),
      if (avatarUrl != null)
        prefs.setString(_key(_kAvatar, userId), avatarUrl!)
      else
        prefs.remove(_key(_kAvatar, userId)),
      prefs.setString(_key(_kGender, userId), gender),
      prefs.setInt(_key(_kElo, userId), eloRating),
      prefs.setInt(_key(_kPlayed, userId), gamesPlayed),
      prefs.setInt(_key(_kWon, userId), gamesWon),
      prefs.setInt(_key(_kChkobbas, userId), totalChkobbas),
    ]);
  }

  // ─── Update helpers ────────────────────────────────────────────────────────

  Future<void> updateDisplayName(String userId, String newName) async {
    if (_loadedUserId != userId) return;
    displayName = newName;
    notifyListeners();
    await _saveToPrefs(userId);
    try {
      await _updateProfile(userId, {'display_name': newName});
    } catch (e) {
      debugPrint('[ProfileService] updateDisplayName DB failed: $e');
    }
  }

  Future<void> updateGender(String userId, String newGender) async {
    if (_loadedUserId != userId) return;
    if (newGender != 'male' && newGender != 'female') return;
    gender = newGender;
    notifyListeners();
    await _saveToPrefs(userId);
    try {
      await _updateProfile(userId, {'gender': newGender});
    } catch (e) {
      debugPrint('[ProfileService] updateGender DB failed: $e');
    }
  }

  Future<void> updateAvatar(String userId, String newAvatarUrl) async {
    if (_loadedUserId != userId) return;
    avatarUrl = newAvatarUrl;
    notifyListeners();
    await _saveToPrefs(userId);
    try {
      await _updateProfile(userId, {'avatar_url': newAvatarUrl});
    } catch (e) {
      debugPrint('[ProfileService] updateAvatar DB failed: $e');
    }
  }

  // ─── Clear (on logout) ─────────────────────────────────────────────────────

  Future<void> clear() async {
    final previousUserId = _loadedUserId;
    ++_loadEpoch;
    _loadedUserId = null;
    _loaded = false;
    _resetMemoryToDefaults();

    final prefs = await SharedPreferences.getInstance();
    final removals = <Future<bool>>[
      prefs.remove(_kName),
      prefs.remove(_kAvatar),
      prefs.remove(_kGender),
      prefs.remove(_kElo),
      prefs.remove(_kPlayed),
      prefs.remove(_kWon),
      prefs.remove(_kChkobbas),
    ];
    if (previousUserId != null) {
      removals.addAll([
        prefs.remove(_key(_kName, previousUserId)),
        prefs.remove(_key(_kAvatar, previousUserId)),
        prefs.remove(_key(_kGender, previousUserId)),
        prefs.remove(_key(_kElo, previousUserId)),
        prefs.remove(_key(_kPlayed, previousUserId)),
        prefs.remove(_key(_kWon, previousUserId)),
        prefs.remove(_key(_kChkobbas, previousUserId)),
      ]);
    }
    await Future.wait(removals);
    notifyListeners();
  }
}
