import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/game_constants.dart';

/// Account- and guest-scoped persistent settings provider.
///
/// Ensures authenticated users retain separate preferences per Supabase user ID,
/// while guest preferences persist locally without leaking across accounts.
class AppSettingsProvider extends ChangeNotifier {
  static const String _guestOwnerKey = 'guest_local';
  static const String _prefix = 'app_settings_v1_';

  String _ownerKey = _guestOwnerKey;
  bool _timerEnabled = true;
  int _timerDurationSeconds = GameConstants.turnTimeout;
  String _defaultAiDifficulty = GameConstants.aiMedium;
  String _aiPersonality = 'respectful';
  bool _reducedMotion = false;
  bool _reactionsEnabled = true;
  String _preferredMascot = 'king';
  bool _chatMuted = false;

  int _syncEpoch = 0;

  String get ownerKey => _ownerKey;
  bool get timerEnabled => _timerEnabled;
  int get timerDurationSeconds => _timerDurationSeconds;
  int get effectiveTimeoutSeconds => _timerEnabled ? _timerDurationSeconds : 0;
  String get defaultAiDifficulty => _defaultAiDifficulty;
  String get aiPersonality => _aiPersonality;
  bool get reducedMotion => _reducedMotion;
  bool get reactionsEnabled => _reactionsEnabled;
  String get preferredMascot => _preferredMascot;
  bool get chatMuted => _chatMuted;

  Future<void> initialize() async {
    await syncWithAccount(userId: null, isAnonymous: true);
  }

  /// Synchronize loaded settings when authentication changes.
  Future<void> syncWithAccount({
    required String? userId,
    required bool isAnonymous,
  }) async {
    final nextKey =
        (userId != null && !isAnonymous) ? 'user_$userId' : _guestOwnerKey;
    if (nextKey == _ownerKey && _syncEpoch > 0) return;

    final epoch = ++_syncEpoch;
    _ownerKey = nextKey;

    try {
      final prefs = await SharedPreferences.getInstance();
      if (epoch != _syncEpoch) return;

      _timerEnabled =
          prefs.getBool('${_prefix}${nextKey}_timerEnabled') ?? true;
      final savedDur = prefs.getInt('${_prefix}${nextKey}_timerDuration') ??
          GameConstants.turnTimeout;
      _timerDurationSeconds =
          (savedDur == 30 || savedDur == 45 || savedDur == 60)
              ? savedDur
              : GameConstants.turnTimeout;
      final savedDiff = prefs.getString('${_prefix}${nextKey}_difficulty') ??
          GameConstants.aiMedium;
      _defaultAiDifficulty = GameConstants.aiDifficulties.contains(savedDiff)
          ? savedDiff
          : GameConstants.aiMedium;
      _aiPersonality =
          prefs.getString('${_prefix}${nextKey}_aiPersonality') ?? 'respectful';
      _reducedMotion =
          prefs.getBool('${_prefix}${nextKey}_reducedMotion') ?? false;
      _reactionsEnabled =
          prefs.getBool('${_prefix}${nextKey}_reactionsEnabled') ?? true;
      _preferredMascot =
          prefs.getString('${_prefix}${nextKey}_mascot') ?? 'king';
      _chatMuted = prefs.getBool('${_prefix}${nextKey}_chatMuted') ?? false;
      notifyListeners();
    } catch (e) {
      debugPrint('[AppSettings] Failed loading prefs: $e');
    }
  }

  Future<void> _saveField(
      Future<void> Function(SharedPreferences prefs, String base)
          writer) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await writer(prefs, '$_prefix$_ownerKey');
    } catch (e) {
      debugPrint('[AppSettings] Failed saving pref: $e');
    }
  }

  Future<void> setTimerEnabled(bool value) async {
    if (_timerEnabled == value) return;
    _timerEnabled = value;
    notifyListeners();
    await _saveField((p, b) => p.setBool('${b}_timerEnabled', value));
  }

  Future<void> setTimerDurationSeconds(int seconds) async {
    if (seconds != 30 && seconds != 45 && seconds != 60) return;
    if (_timerDurationSeconds == seconds) return;
    _timerDurationSeconds = seconds;
    notifyListeners();
    await _saveField((p, b) => p.setInt('${b}_timerDuration', seconds));
  }

  Future<void> setDefaultAiDifficulty(String difficulty) async {
    if (!GameConstants.aiDifficulties.contains(difficulty)) return;
    if (_defaultAiDifficulty == difficulty) return;
    _defaultAiDifficulty = difficulty;
    notifyListeners();
    await _saveField((p, b) => p.setString('${b}_difficulty', difficulty));
  }

  Future<void> setAiPersonality(String personality) async {
    const allowed = {
      'calm',
      'competitive',
      'confident',
      'playful',
      'respectful'
    };
    if (!allowed.contains(personality) || _aiPersonality == personality) return;
    _aiPersonality = personality;
    notifyListeners();
    await _saveField((p, b) => p.setString('${b}_aiPersonality', personality));
  }

  Future<void> setReducedMotion(bool value) async {
    if (_reducedMotion == value) return;
    _reducedMotion = value;
    notifyListeners();
    await _saveField((p, b) => p.setBool('${b}_reducedMotion', value));
  }

  Future<void> setReactionsEnabled(bool value) async {
    if (_reactionsEnabled == value) return;
    _reactionsEnabled = value;
    notifyListeners();
    await _saveField((p, b) => p.setBool('${b}_reactionsEnabled', value));
  }

  Future<void> setPreferredMascot(String character) async {
    if (character != 'king' && character != 'queen') return;
    if (_preferredMascot == character) return;
    _preferredMascot = character;
    notifyListeners();
    await _saveField((p, b) => p.setString('${b}_mascot', character));
  }

  Future<void> setChatMuted(bool value) async {
    if (_chatMuted == value) return;
    _chatMuted = value;
    notifyListeners();
    await _saveField((p, b) => p.setBool('${b}_chatMuted', value));
  }
}
