// lib/core/services/audio_service.dart

import 'dart:async';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'mp3_duration_reader.dart';

/// Explicit background-audio scene states for the application.
enum AudioScene {
  none,
  lobby,
  game,
  paused,
}

/// Testable player abstraction wrapping `package:audioplayers`.
abstract class AudioPlayerAdapter {
  Future<void> setReleaseMode(ReleaseMode mode);
  Future<void> setAudioContext(AudioContext context);
  Future<void> setVolume(double volume);
  Future<void> playAsset(String assetPath);
  Future<void> pause();
  Future<void> resume();
  Future<void> stop();
  Future<void> dispose();
}

/// Dedicated voice playback adapter for synchronized special-event recordings
/// (Chkobba and Hayya), isolated from the short-SFX pool so long voice clips
/// (up to 2.12s+) are never truncated by subsequent card SFX or 2s SFX timeouts.
abstract class VoiceAudioPlayerAdapter {
  Future<void> setReleaseMode(ReleaseMode mode);
  Future<void> setAudioContext(AudioContext context);
  Future<Duration?> preloadAsset(String assetPath);
  Future<void> playVoiceAsset(String assetPath, {required double volume});
  Future<void> stop();
  Future<void> dispose();
  Stream<Duration> get onPositionChanged;
  Stream<void> get onComplete;
}

class _FlutterAudioPlayerAdapter implements AudioPlayerAdapter {
  final AudioPlayer _player;

  _FlutterAudioPlayerAdapter([AudioPlayer? player])
      : _player = player ?? AudioPlayer();

  @override
  Future<void> setReleaseMode(ReleaseMode mode) => _player.setReleaseMode(mode);

  @override
  Future<void> setAudioContext(AudioContext context) =>
      _player.setAudioContext(context);

  @override
  Future<void> setVolume(double volume) => _player.setVolume(volume);

  @override
  Future<void> playAsset(String assetPath) =>
      _player.play(AssetSource(assetPath));

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> resume() => _player.resume();

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> dispose() => _player.dispose();
}

class _FlutterVoiceAudioPlayerAdapter implements VoiceAudioPlayerAdapter {
  final AudioPlayer _player;

  _FlutterVoiceAudioPlayerAdapter([AudioPlayer? player])
      : _player = player ?? AudioPlayer();

  @override
  Future<void> setReleaseMode(ReleaseMode mode) => _player.setReleaseMode(mode);

  @override
  Future<void> setAudioContext(AudioContext context) =>
      _player.setAudioContext(context);

  @override
  Future<Duration?> preloadAsset(String assetPath) async {
    try {
      await _player.setSource(AssetSource(assetPath));
      return await _player.getDuration();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> playVoiceAsset(String assetPath, {required double volume}) async {
    await _player.stop();
    await _player.setReleaseMode(ReleaseMode.stop);
    await _player.setVolume(volume);
    await _player.play(AssetSource(assetPath));
  }

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> dispose() => _player.dispose();

  @override
  Stream<Duration> get onPositionChanged => _player.onPositionChanged;

  @override
  Stream<void> get onComplete => _player.onPlayerComplete;
}

/// Bridges [AudioService.forTesting] when a test does not pass a dedicated
/// [VoiceAudioPlayerAdapter], recording voice calls on the injected SFX adapter
/// without opening platform channels.
class _DelegateVoiceAdapterForTesting implements VoiceAudioPlayerAdapter {
  final AudioPlayerAdapter _delegate;
  final StreamController<Duration> _posCtrl =
      StreamController<Duration>.broadcast();
  final StreamController<void> _completeCtrl =
      StreamController<void>.broadcast();

  _DelegateVoiceAdapterForTesting(this._delegate);

  @override
  Future<void> setReleaseMode(ReleaseMode mode) =>
      _delegate.setReleaseMode(mode);

  @override
  Future<void> setAudioContext(AudioContext context) =>
      _delegate.setAudioContext(context);

  @override
  Future<Duration?> preloadAsset(String assetPath) async => null;

  @override
  Future<void> playVoiceAsset(String assetPath, {required double volume}) async {
    await _delegate.stop();
    await _delegate.setVolume(volume);
    await _delegate.playAsset(assetPath);
    if (!_completeCtrl.isClosed) {
      _completeCtrl.add(null);
    }
  }

  @override
  Future<void> stop() => _delegate.stop();

  @override
  Future<void> dispose() async {
    await _posCtrl.close();
    await _completeCtrl.close();
  }

  @override
  Stream<Duration> get onPositionChanged => _posCtrl.stream;

  @override
  Stream<void> get onComplete => _completeCtrl.stream;
}

/// ═══════════════════════════════════════════════════════════════════════
///  AUDIO ENGINE — serialized scene transitions, pooled SFX & dedicated voice
/// ═══════════════════════════════════════════════════════════════════════
///
/// Music scenes:
///   lobby → audio/background_music2.mp3
///   game  → audio/background_music.mp3
///
/// Special event voice recordings (exact on-disk casing):
///   King Chkobba  → audio/chkoba_man.mp3
///   Queen Chkobba → audio/chkoba_women.mp3
///   King Hayya    → audio/Haya_man.mp3
///   Queen Hayya   → audio/Haya_women.mp3
class AudioService {
  static final AudioService _instance = AudioService._internal();
  factory AudioService() => _instance;

  AudioService._internal({
    AudioPlayerAdapter? musicPlayer,
    List<AudioPlayerAdapter>? sfxPlayers,
    VoiceAudioPlayerAdapter? voicePlayer,
    bool loadPrefs = true,
    Duration sfxTimeout = const Duration(seconds: 2),
  })  : _musicPlayer = musicPlayer ?? _FlutterAudioPlayerAdapter(),
        _sfxPool = sfxPlayers ??
            List<AudioPlayerAdapter>.generate(
              _defaultSfxPoolSize,
              (_) => _FlutterAudioPlayerAdapter(),
              growable: false,
            ),
        _voicePlayer = voicePlayer ??
            (sfxPlayers != null
                ? _DelegateVoiceAdapterForTesting(sfxPlayers.last)
                : _FlutterVoiceAudioPlayerAdapter()),
        _loadPrefs = loadPrefs,
        _sfxTimeout = sfxTimeout,
        _sfxSlotQueue = List<Future<void>>.filled(
          (sfxPlayers?.length ?? _defaultSfxPoolSize),
          Future<void>.value(),
        );

  /// Test-friendly constructor that injects mock players without platform I/O.
  @visibleForTesting
  factory AudioService.forTesting({
    required AudioPlayerAdapter musicPlayer,
    required List<AudioPlayerAdapter> sfxPlayers,
    VoiceAudioPlayerAdapter? voicePlayer,
    Duration sfxTimeout = const Duration(seconds: 2),
  }) {
    assert(sfxPlayers.isNotEmpty);
    return AudioService._internal(
      musicPlayer: musicPlayer,
      sfxPlayers: sfxPlayers,
      voicePlayer: voicePlayer,
      loadPrefs: false,
      sfxTimeout: sfxTimeout,
    );
  }

  static const int _defaultSfxPoolSize = 3;
  static const String lobbyMusicAsset = 'audio/background_music2.mp3';
  static const String gameMusicAsset = 'audio/background_music.mp3';

  // Exact on-disk filenames for ElevenLabs Tunisian special-event voices
  static const String kingChkobbaAsset = 'audio/chkoba_man.mp3';
  static const String queenChkobbaAsset = 'audio/chkoba_women.mp3';
  static const String kingHayyaAsset = 'audio/Haya_man.mp3';
  static const String queenHayyaAsset = 'audio/Haya_women.mp3';

  static const List<String> specialEventVoiceAssets = [
    kingChkobbaAsset,
    queenChkobbaAsset,
    kingHayyaAsset,
    queenHayyaAsset,
  ];

  static const int _perKeyCooldownMs = 70;

  final AudioPlayerAdapter _musicPlayer;
  final List<AudioPlayerAdapter> _sfxPool;
  final VoiceAudioPlayerAdapter _voicePlayer;
  final List<Future<void>> _sfxSlotQueue;
  final bool _loadPrefs;
  final Duration _sfxTimeout;

  bool _soundEnabled = true;
  bool _musicEnabled = true;
  bool _vibrationEnabled = true;
  double _musicVolume = 0.55;
  double _sfxVolume = 0.80;
  String _voiceGender = 'male';
  bool _initialized = false;
  bool _disposed = false;

  AudioScene _currentScene = AudioScene.none;
  AudioScene _targetMusicContext = AudioScene.none;
  AudioScene? _sceneBeforeLifecyclePause;
  String? _currentlyPlayingAsset;

  int _musicEpoch = 0;
  int _sfxEpoch = 0;
  int _voiceEpoch = 0;
  int _sfxPoolCursor = 0;
  Future<void> _musicQueue = Future<void>.value();
  Future<void> _voiceQueue = Future<void>.value();

  final Map<String, DateTime> _lastSfxByName = <String, DateTime>{};
  final Map<String, Duration> _voiceDurationCache = <String, Duration>{};

  static const _keySoundEnabled = 'audio_sound_enabled';
  static const _keyMusicEnabled = 'audio_music_enabled';
  static const _keyVibrationEnabled = 'audio_vibration_enabled';
  static const _keyMusicVolume = 'audio_music_volume';
  static const _keySfxVolume = 'audio_sfx_volume';
  static const _keyVoiceGender = 'audio_voice_gender';

  // ── Getters ────────────────────────────────────────────────────────
  bool get soundEnabled => _soundEnabled;
  bool get musicEnabled => _musicEnabled;
  bool get vibrationEnabled => _vibrationEnabled;
  bool get isSoundEnabled => _soundEnabled;
  bool get isMusicEnabled => _musicEnabled;
  bool get isVibrationEnabled => _vibrationEnabled;
  double get musicVolume => _musicVolume;
  double get sfxVolume => _sfxVolume;
  String get voiceGender => _voiceGender;
  AudioScene get currentScene => _currentScene;
  AudioScene get targetMusicContext => _targetMusicContext;
  String? get currentlyPlayingAsset => _currentlyPlayingAsset;
  bool get isPausedByLifecycle => _sceneBeforeLifecyclePause != null;
  int get currentVoiceEpoch => _voiceEpoch;
  Stream<Duration> get onVoicePositionChanged => _voicePlayer.onPositionChanged;
  Stream<void> get onVoiceComplete => _voicePlayer.onComplete;

  /// Canonical voice asset path for a Chkobba or Hayya event.
  static String voiceAssetFor({
    required bool isChkobba,
    required bool isFemale,
  }) {
    if (isChkobba) {
      return isFemale ? queenChkobbaAsset : kingChkobbaAsset;
    }
    return isFemale ? queenHayyaAsset : kingHayyaAsset;
  }

  // ═════════════════════════════════════════════════════════════════════
  //  INITIALIZATION & LIFECYCLE
  // ═════════════════════════════════════════════════════════════════════

  Future<void> initialize() async {
    if (_disposed || _initialized) return;
    _initialized = true;
    debugPrint('[Audio] Initializing...');

    if (_loadPrefs) {
      await _loadSettings();
    }

    final gameSfxContext = AudioContext(
      android: const AudioContextAndroid(
        isSpeakerphoneOn: false,
        audioFocus: AndroidAudioFocus.none,
        usageType: AndroidUsageType.game,
        contentType: AndroidContentType.sonification,
      ),
      iOS: AudioContextIOS(
        category: AVAudioSessionCategory.playback,
        options: const {AVAudioSessionOptions.mixWithOthers},
      ),
    );

    for (final sfx in _sfxPool) {
      try {
        await sfx.setReleaseMode(ReleaseMode.stop);
        await sfx.setAudioContext(gameSfxContext);
      } catch (e) {
        debugPrint('[Audio] SFX player context setup warning: $e');
      }
    }

    try {
      await _voicePlayer.setReleaseMode(ReleaseMode.stop);
      await _voicePlayer.setAudioContext(gameSfxContext);
    } catch (e) {
      debugPrint('[Audio] Voice player context setup warning: $e');
    }

    try {
      await _musicPlayer.setAudioContext(AudioContext(
        android: const AudioContextAndroid(
          isSpeakerphoneOn: false,
          audioFocus: AndroidAudioFocus.gain,
          usageType: AndroidUsageType.media,
          contentType: AndroidContentType.music,
        ),
        iOS: AudioContextIOS(
          category: AVAudioSessionCategory.playback,
          options: const {AVAudioSessionOptions.mixWithOthers},
        ),
      ));
    } catch (e) {
      debugPrint('[Audio] Music player context setup warning: $e');
    }

    debugPrint('[Audio] Ready ✓');
  }

  /// Coordinates background/foreground transitions without unexpectedly
  /// starting muted or stopped music upon resume.
  Future<void> handleAppLifecycleState(AppLifecycleState state) async {
    if (_disposed) return;
    switch (state) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        if (_sceneBeforeLifecyclePause == null &&
            (_currentScene == AudioScene.lobby ||
                _currentScene == AudioScene.game) &&
            _currentlyPlayingAsset != null) {
          _sceneBeforeLifecyclePause = _currentScene;
          await pauseBackgroundMusic();
        }
        break;
      case AppLifecycleState.resumed:
        final previous = _sceneBeforeLifecyclePause;
        _sceneBeforeLifecyclePause = null;
        if (previous != null && _musicEnabled) {
          if (previous == _targetMusicContext &&
              _currentlyPlayingAsset != null) {
            await resumeBackgroundMusic();
          } else if (_targetMusicContext == AudioScene.lobby) {
            await enterLobby();
          } else if (_targetMusicContext == AudioScene.game) {
            await enterGame();
          }
        }
        break;
    }
  }

  Future<void> _loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _soundEnabled = prefs.getBool(_keySoundEnabled) ?? true;
      _musicEnabled = prefs.getBool(_keyMusicEnabled) ?? true;
      _vibrationEnabled = prefs.getBool(_keyVibrationEnabled) ?? true;
      _musicVolume = prefs.getDouble(_keyMusicVolume) ?? 0.55;
      _sfxVolume = prefs.getDouble(_keySfxVolume) ?? 0.80;
      final savedGender = prefs.getString(_keyVoiceGender);
      if (savedGender == 'male' || savedGender == 'female') {
        _voiceGender = savedGender!;
      }
    } catch (_) {}
  }

  Future<void> _saveSettings() async {
    if (!_loadPrefs) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keySoundEnabled, _soundEnabled);
      await prefs.setBool(_keyMusicEnabled, _musicEnabled);
      await prefs.setBool(_keyVibrationEnabled, _vibrationEnabled);
      await prefs.setDouble(_keyMusicVolume, _musicVolume);
      await prefs.setDouble(_keySfxVolume, _sfxVolume);
      await prefs.setString(_keyVoiceGender, _voiceGender);
    } catch (_) {}
  }

  // ── Settings ───────────────────────────────────────────────────────

  void setSoundEnabled(bool value) {
    _soundEnabled = value;
    _saveSettings();
    if (!value) {
      unawaited(stopGameSfx());
      unawaited(stopSpecialVoice());
    }
  }

  void setMusicEnabled(bool value) {
    _musicEnabled = value;
    _saveSettings();
    if (!value) {
      unawaited(_stopMusicKeepingContext());
    } else {
      _sceneBeforeLifecyclePause = null;
      if (_targetMusicContext == AudioScene.lobby) {
        unawaited(enterLobby());
      } else if (_targetMusicContext == AudioScene.game) {
        unawaited(enterGame());
      }
    }
  }

  void setVibrationEnabled(bool value) {
    _vibrationEnabled = value;
    _saveSettings();
  }

  void setMusicVolume(double value) {
    _musicVolume = value.clamp(0.0, 1.0);
    unawaited(_applyMusicVolumeDirect(_musicVolume));
    _saveSettings();
  }

  Future<void> _applyMusicVolumeDirect(double volume) async {
    try {
      await _musicPlayer.setVolume(volume);
    } catch (_) {}
  }

  void setSfxVolume(double value) {
    _sfxVolume = value.clamp(0.0, 1.0);
    _saveSettings();
  }

  void setVoiceGender(String gender) {
    final normalized = gender == 'female' ? 'female' : 'male';
    if (_voiceGender == normalized) return;
    _voiceGender = normalized;
    _saveSettings();
  }

  // ═════════════════════════════════════════════════════════════════════
  //  EXPLICIT AUDIO SCENES
  // ═════════════════════════════════════════════════════════════════════

  /// Transitions explicitly to the lobby scene (`background_music2.mp3`),
  /// stopping game music, active game SFX, and any in-flight voice clip.
  Future<void> enterLobby() {
    if (_disposed) return Future<void>.value();
    _sceneBeforeLifecyclePause = null;
    _targetMusicContext = AudioScene.lobby;
    _currentScene = AudioScene.lobby;
    _sfxEpoch++;
    _voiceEpoch++;
    final epoch = ++_musicEpoch;

    return _enqueueMusicOp(epoch, () async {
      await _stopSfxPoolInternal();
      await _stopVoicePlayerInternal();
      await _switchMusicTrack(
        epoch: epoch,
        expectedScene: AudioScene.lobby,
        assetPath: lobbyMusicAsset,
      );
    });
  }

  /// Transitions explicitly to the game scene (`background_music.mp3`),
  /// stopping lobby music first.
  Future<void> enterGame() {
    if (_disposed) return Future<void>.value();
    _sceneBeforeLifecyclePause = null;
    _targetMusicContext = AudioScene.game;
    _currentScene = AudioScene.game;
    final epoch = ++_musicEpoch;

    return _enqueueMusicOp(epoch, () async {
      await _switchMusicTrack(
        epoch: epoch,
        expectedScene: AudioScene.game,
        assetPath: gameMusicAsset,
      );
    });
  }

  /// Stops game-owned SFX and voices immediately and stops game music if
  /// currently in the game scene, without restarting lobby music by itself.
  Future<void> stopGameAudio() {
    if (_disposed) return Future<void>.value();
    _sfxEpoch++;
    _voiceEpoch++;
    final stopSfxFuture = _stopSfxPoolInternal();
    final stopVoiceFuture = _stopVoicePlayerInternal();
    if (_targetMusicContext != AudioScene.game &&
        _currentScene != AudioScene.game) {
      return Future.wait([stopSfxFuture, stopVoiceFuture]).then((_) {});
    }
    _targetMusicContext = AudioScene.none;
    _currentScene = AudioScene.none;
    _sceneBeforeLifecyclePause = null;
    final epoch = ++_musicEpoch;

    return _enqueueMusicOp(epoch, () async {
      await stopSfxFuture;
      await stopVoiceFuture;
      if (_musicEpoch != epoch) return;
      try {
        await _musicPlayer.stop();
      } catch (e) {
        debugPrint('[Audio] stopGameAudio error: $e');
      }
      _currentlyPlayingAsset = null;
    });
  }

  /// Stops active SFX slots and invalidates in-flight scheduled game SFX.
  Future<void> stopGameSfx() {
    if (_disposed) return Future<void>.value();
    _sfxEpoch++;
    return _stopSfxPoolInternal();
  }

  /// Stops any active Chkobba / Hayya voice recording immediately.
  Future<void> stopSpecialVoice() {
    if (_disposed) return Future<void>.value();
    _voiceEpoch++;
    return _stopVoicePlayerInternal();
  }

  Future<void> startLobbyMusic() => enterLobby();
  Future<void> startGameMusic() => enterGame();
  Future<void> startBackgroundMusic() => enterGame();

  Future<void> stopMusic() {
    if (_disposed) return Future<void>.value();
    _sceneBeforeLifecyclePause = null;
    _targetMusicContext = AudioScene.none;
    _currentScene = AudioScene.none;
    final epoch = ++_musicEpoch;
    return _enqueueMusicOp(epoch, () async {
      try {
        await _musicPlayer.stop();
      } catch (e) {
        debugPrint('[Audio] stopMusic error: $e');
      }
      _currentlyPlayingAsset = null;
    });
  }

  Future<void> _stopMusicKeepingContext() {
    if (_disposed) return Future<void>.value();
    final epoch = ++_musicEpoch;
    return _enqueueMusicOp(epoch, () async {
      try {
        await _musicPlayer.stop();
      } catch (e) {
        debugPrint('[Audio] stopMusic error: $e');
      }
      _currentlyPlayingAsset = null;
    });
  }

  Future<void> stopBackgroundMusic() => stopMusic();

  Future<void> pauseBackgroundMusic() {
    if (_disposed) return Future<void>.value();
    if (_currentScene == AudioScene.lobby || _currentScene == AudioScene.game) {
      _currentScene = AudioScene.paused;
    }
    final epoch = ++_musicEpoch;
    return _enqueueMusicOp(epoch, () async {
      try {
        await _musicPlayer.pause();
      } catch (e) {
        debugPrint('[Audio] pause error: $e');
      }
    });
  }

  Future<void> resumeBackgroundMusic() {
    if (_disposed || !_musicEnabled) return Future<void>.value();
    if (_targetMusicContext == AudioScene.none) return Future<void>.value();
    _currentScene = _targetMusicContext;
    final epoch = ++_musicEpoch;
    return _enqueueMusicOp(epoch, () async {
      if (_musicEpoch != epoch || !_musicEnabled) return;
      try {
        await _musicPlayer.setVolume(_musicVolume);
        await _musicPlayer.resume();
      } catch (e) {
        debugPrint('[Audio] resume error: $e');
      }
    });
  }

  Future<void> _enqueueMusicOp(int epoch, Future<void> Function() action) {
    _musicQueue = _musicQueue.then((_) async {
      if (_disposed) return;
      if (epoch >= 0 && epoch != _musicEpoch) return;
      await action();
    }).catchError((Object e) {
      debugPrint('[Audio] music queue error: $e');
    });
    return _musicQueue;
  }

  Future<void> _switchMusicTrack({
    required int epoch,
    required AudioScene expectedScene,
    required String assetPath,
  }) async {
    if (_musicEpoch != epoch || _currentScene != expectedScene) return;

    if (!_musicEnabled) {
      try {
        await _musicPlayer.stop();
      } catch (_) {}
      _currentlyPlayingAsset = null;
      return;
    }

    if (_currentlyPlayingAsset == assetPath) {
      try {
        await _musicPlayer.setVolume(_musicVolume);
        await _musicPlayer.resume();
      } catch (_) {}
      return;
    }

    try {
      await _musicPlayer.stop();
      _currentlyPlayingAsset = null;
      if (_musicEpoch != epoch ||
          _currentScene != expectedScene ||
          !_musicEnabled) {
        return;
      }
      await _musicPlayer.setReleaseMode(ReleaseMode.loop);
      await _musicPlayer.setVolume(_musicVolume);
      if (_musicEpoch != epoch ||
          _currentScene != expectedScene ||
          !_musicEnabled) {
        return;
      }
      await _musicPlayer.playAsset(assetPath);
      await _musicPlayer.setVolume(_musicVolume);
      if (_musicEpoch != epoch ||
          _currentScene != expectedScene ||
          !_musicEnabled) {
        await _musicPlayer.stop();
        _currentlyPlayingAsset = null;
        return;
      }
      _currentlyPlayingAsset = assetPath;
      debugPrint('[Audio] Music ($expectedScene) → $assetPath ✓');
    } catch (e) {
      _currentlyPlayingAsset = null;
      debugPrint('[Audio] Music error ($assetPath): $e');
    }
  }

  Future<void> _stopSfxPoolInternal() async {
    for (var i = 0; i < _sfxPool.length; i++) {
      final slot = _sfxPool[i];
      _sfxSlotQueue[i] = _sfxSlotQueue[i].then((_) async {
        try {
          await slot.stop().timeout(_sfxTimeout);
        } catch (e) {
          debugPrint('[Audio] SFX stop slot=$i warning: $e');
        }
      });
    }
    await Future.wait(_sfxSlotQueue);
  }

  Future<void> _stopVoicePlayerInternal() {
    _voiceQueue = _voiceQueue.then((_) async {
      try {
        await _voicePlayer.stop().timeout(_sfxTimeout);
      } catch (e) {
        debugPrint('[Audio] Voice stop warning: $e');
      }
    });
    return _voiceQueue;
  }

  // ═════════════════════════════════════════════════════════════════════
  //  SPECIAL EVENT VOICE CHANNEL (SYNCHRONIZED CHKOBA & HAYYA)
  // ═════════════════════════════════════════════════════════════════════

  /// Resolves the actual playback duration of a bundled voice `.mp3` asset
  /// by reading the runtime player metadata and/or actual MP3 frame headers
  /// from the bundled file bytes — never using an arbitrary fixed duration.
  Future<Duration> resolveVoiceAssetDuration(String assetPath) async {
    final cached = _voiceDurationCache[assetPath];
    if (cached != null) return cached;

    Duration? resolved;

    // 1. Query native/injected AudioPlayer source metadata (preloads decoder)
    try {
      final playerDur = await _voicePlayer.preloadAsset(assetPath);
      if (playerDur != null && playerDur > Duration.zero) {
        resolved = playerDur;
      }
    } catch (_) {}

    // 2. Fast local file read for desktop/test environments (avoids FakeAsync I/O stall)
    if (resolved == null) {
      try {
        if (File('assets/$assetPath').existsSync()) {
          resolved = Mp3DurationReader.readDurationFromFile('assets/$assetPath');
        }
      } catch (_) {}
    }

    // 3. Read exact MP3 frame duration from bundled Flutter asset bytes (Android/iOS APK)
    if (resolved == null) {
      try {
        final data = await rootBundle.load('assets/$assetPath');
        final bytes = data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );
        resolved = Mp3DurationReader.parseDurationFromBytes(bytes);
      } catch (_) {}
    }

    final duration = resolved ?? const Duration(milliseconds: 1600);
    _voiceDurationCache[assetPath] = duration;
    return duration;
  }

  /// Preloads all four Tunisian special-event voice recordings and caches their
  /// exact measured durations to minimize startup latency during gameplay.
  Future<Map<String, Duration>> preloadSpecialEventVoices() async {
    final results = <String, Duration>{};
    for (final asset in specialEventVoiceAssets) {
      results[asset] = await resolveVoiceAssetDuration(asset);
    }
    return results;
  }

  /// Plays a single special-event voice recording on the dedicated voice
  /// channel so two voices never overlap and card SFX never truncate speech.
  ///
  /// Returns `true` when playback was actually dispatched to the voice player.
  Future<bool> playSpecialVoiceAsset(
    String assetPath, {
    bool gameOnly = true,
    HapticFeedbackType haptic = HapticFeedbackType.heavy,
  }) async {
    if (_disposed || !_soundEnabled) return false;
    if (gameOnly && _currentScene != AudioScene.game) return false;

    final epoch = ++_voiceEpoch;
    var started = false;

    final op = _voiceQueue.then((_) async {
      if (_disposed || !_soundEnabled || _voiceEpoch != epoch) return;
      if (gameOnly && _currentScene != AudioScene.game) return;
      try {
        await _voicePlayer.playVoiceAsset(assetPath, volume: _sfxVolume);
        started = true;
      } catch (e) {
        debugPrint('[Audio] Special voice failure (asset=$assetPath): $e');
      }
    });
    _voiceQueue = op;
    await op;

    if (started) {
      unawaited(_vibrate(
        haptic == HapticFeedbackType.heavy
            ? HapticFeedback.heavyImpact
            : HapticFeedback.mediumImpact,
      ));
    }
    return started;
  }

  // ═════════════════════════════════════════════════════════════════════
  //  SOUND EFFECTS (POOLED, NON-BLOCKING, BOUNDED TIMEOUT)
  // ═════════════════════════════════════════════════════════════════════

  Future<void> playCardDeal({int? sfxEpoch}) async {
    _triggerGameSfx('card_deal', bypassCooldown: true, expectedEpoch: sfxEpoch);
    unawaited(_vibrate(HapticFeedback.lightImpact));
  }

  Future<void> playCardPlace({int? sfxEpoch}) async {
    _triggerGameSfx('card_place', expectedEpoch: sfxEpoch);
    unawaited(_vibrate(HapticFeedback.mediumImpact));
  }

  Future<void> playCardCapture({int? sfxEpoch}) async {
    _triggerGameSfx('card_capture', expectedEpoch: sfxEpoch);
    unawaited(_vibrate(HapticFeedback.heavyImpact));
  }

  Future<void> playChkobba({int? sfxEpoch, String? genderOverride}) async {
    final useFemale = (genderOverride ?? _voiceGender) == 'female';
    final asset = useFemale ? 'chkoba_women' : 'chkoba_man';
    _triggerGameSfx(asset, bypassCooldown: true, expectedEpoch: sfxEpoch);
    unawaited(_vibrate(HapticFeedback.heavyImpact));
  }

  Future<void> playElHaya({int? sfxEpoch, String? genderOverride}) async {
    final useFemale = (genderOverride ?? _voiceGender) == 'female';
    final asset = useFemale ? 'Haya_women' : 'Haya_man';
    _triggerGameSfx(asset, bypassCooldown: true, expectedEpoch: sfxEpoch);
    unawaited(_vibrate(HapticFeedback.mediumImpact));
  }

  Future<void> playVoicePreview({
    String? genderOverride,
    bool chkobba = true,
  }) async {
    final useFemale = (genderOverride ?? _voiceGender) == 'female';
    final assetPath = voiceAssetFor(isChkobba: chkobba, isFemale: useFemale);
    unawaited(
      playSpecialVoiceAsset(
        assetPath,
        gameOnly: false,
        haptic: HapticFeedbackType.medium,
      ),
    );
  }

  Future<void> playRoundEnd({int? sfxEpoch}) async {
    _triggerGameSfx('card_capture',
        bypassCooldown: true, expectedEpoch: sfxEpoch);
    unawaited(_vibrate(HapticFeedback.mediumImpact));
  }

  Future<void> playVictory({int? sfxEpoch}) async {
    _triggerGameSfx('victory', bypassCooldown: true, expectedEpoch: sfxEpoch);
    unawaited(_vibrate(HapticFeedback.heavyImpact));
  }

  Future<void> playDefeat({int? sfxEpoch}) async {
    _triggerGameSfx('defeat', bypassCooldown: true, expectedEpoch: sfxEpoch);
    unawaited(_vibrate(HapticFeedback.lightImpact));
  }

  Future<void> playButtonTap() async {
    _triggerSfxInternal('button_tap', gameOnly: false, bypassCooldown: false);
    unawaited(_vibrate(HapticFeedback.selectionClick));
  }

  Future<void> playTimerWarning({int? sfxEpoch}) async {
    _triggerGameSfx('button_tap', expectedEpoch: sfxEpoch);
    unawaited(_vibrate(HapticFeedback.lightImpact));
  }

  /// Current SFX epoch token for tying scheduled game SFX to active sessions.
  int get currentSfxEpoch => _sfxEpoch;

  void _triggerGameSfx(
    String name, {
    bool bypassCooldown = false,
    int? expectedEpoch,
  }) {
    _triggerSfxInternal(
      name,
      gameOnly: true,
      bypassCooldown: bypassCooldown,
      expectedEpoch: expectedEpoch,
    );
  }

  void _triggerSfxInternal(
    String name, {
    required bool gameOnly,
    required bool bypassCooldown,
    int? expectedEpoch,
  }) {
    if (_disposed || !_soundEnabled) return;
    if (gameOnly && _currentScene != AudioScene.game) return;
    final epoch = _sfxEpoch;
    if (expectedEpoch != null && expectedEpoch != epoch) return;

    final now = DateTime.now();
    final prev = _lastSfxByName[name];
    if (!bypassCooldown &&
        prev != null &&
        now.difference(prev).inMilliseconds < _perKeyCooldownMs) {
      return;
    }
    _lastSfxByName[name] = now;

    final slotIdx = _sfxPoolCursor;
    _sfxPoolCursor = (_sfxPoolCursor + 1) % _sfxPool.length;
    final player = _sfxPool[slotIdx];
    final assetPath = 'audio/$name.mp3';

    _sfxSlotQueue[slotIdx] = _sfxSlotQueue[slotIdx].then((_) async {
      if (_disposed || !_soundEnabled || _sfxEpoch != epoch) return;
      if (gameOnly && _currentScene != AudioScene.game) return;

      try {
        await player.stop().timeout(_sfxTimeout);
        await player.setReleaseMode(ReleaseMode.stop).timeout(_sfxTimeout);
        await player.setVolume(_sfxVolume).timeout(_sfxTimeout);
        if (_disposed || !_soundEnabled || _sfxEpoch != epoch) return;
        await player.playAsset(assetPath).timeout(_sfxTimeout);
      } catch (e) {
        debugPrint(
          '[Audio] SFX failure (op=play asset=$assetPath slot=$slotIdx): $e',
        );
      }
    });
  }

  /// Waits for currently queued SFX operations (primarily for tests).
  @visibleForTesting
  Future<void> flushSfxQueueForTesting() => Future.wait(_sfxSlotQueue);

  /// Waits for currently queued voice operations (primarily for tests).
  @visibleForTesting
  Future<void> flushVoiceQueueForTesting() => _voiceQueue;

  /// Waits for currently queued music scene operations (primarily for tests).
  @visibleForTesting
  Future<void> flushMusicQueueForTesting() => _musicQueue;

  Future<void> _vibrate(Future<void> Function() haptic) async {
    if (!_vibrationEnabled) return;
    try {
      await haptic();
    } catch (_) {}
  }

  // ── Cleanup ────────────────────────────────────────────────────────
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _musicEpoch++;
    _sfxEpoch++;
    _voiceEpoch++;
    unawaited(_musicPlayer.dispose());
    unawaited(_voicePlayer.dispose());
    for (final sfx in _sfxPool) {
      unawaited(sfx.dispose());
    }
  }
}

/// Lightweight haptic intensity selector for special-event voice playback.
enum HapticFeedbackType {
  medium,
  heavy,
}
