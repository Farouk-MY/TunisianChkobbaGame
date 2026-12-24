import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chkobba_tn/core/services/audio_service.dart';

class _FakeAudioPlayerAdapter implements AudioPlayerAdapter {
  final List<String> calls = <String>[];
  final List<String> playedAssets = <String>[];

  bool hangNextPlay = false;
  bool failNextPlay = false;
  bool throwOnStop = false;
  double lastVolume = 1.0;
  ReleaseMode? lastReleaseMode;

  Completer<void>? _hungPlayCompleter;

  void releaseHungPlay() {
    if (_hungPlayCompleter != null && !_hungPlayCompleter!.isCompleted) {
      _hungPlayCompleter!.complete();
    }
  }

  @override
  Future<void> setReleaseMode(ReleaseMode mode) async {
    lastReleaseMode = mode;
    calls.add('setReleaseMode:${mode.name}');
  }

  @override
  Future<void> setAudioContext(AudioContext context) async {
    calls.add('setAudioContext');
  }

  @override
  Future<void> setVolume(double volume) async {
    lastVolume = volume;
    calls.add('setVolume:${volume.toStringAsFixed(2)}');
  }

  @override
  Future<void> playAsset(String assetPath) async {
    calls.add('play:$assetPath');
    playedAssets.add(assetPath);
    if (failNextPlay) {
      failNextPlay = false;
      throw StateError('Simulated player failure');
    }
    if (hangNextPlay) {
      hangNextPlay = false;
      _hungPlayCompleter = Completer<void>();
      return _hungPlayCompleter!.future;
    }
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
  }

  @override
  Future<void> resume() async {
    calls.add('resume');
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
    releaseHungPlay();
    if (throwOnStop) {
      throw StateError('Simulated stop error');
    }
  }

  @override
  Future<void> dispose() async {
    calls.add('dispose');
    releaseHungPlay();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AudioService scene transitions, SFX pooling & lifecycle', () {
    test(
        'rapid Lobby -> Game -> Lobby serialized transition leaves only lobby music active',
        () async {
      final music = _FakeAudioPlayerAdapter();
      final sfx = List.generate(3, (_) => _FakeAudioPlayerAdapter());
      final audio = AudioService.forTesting(
        musicPlayer: music,
        sfxPlayers: sfx,
        sfxTimeout: const Duration(milliseconds: 50),
      );

      await audio.initialize();

      // Trigger transitions rapidly without awaiting in between
      final f1 = audio.enterLobby();
      final f2 = audio.enterGame();
      final f3 = audio.enterLobby();
      await Future.wait([f1, f2, f3]);

      expect(audio.currentScene, AudioScene.lobby);
      expect(audio.targetMusicContext, AudioScene.lobby);
      expect(audio.currentlyPlayingAsset, AudioService.lobbyMusicAsset);
      expect(music.playedAssets.last, AudioService.lobbyMusicAsset);

      // Re-entering lobby while lobby music is already active does not restart playback
      final countBefore = music.playedAssets.length;
      await audio.enterLobby();
      expect(music.playedAssets.length, countBefore);
      expect(audio.currentlyPlayingAsset, AudioService.lobbyMusicAsset);

      audio.dispose();
    });

    test(
        'exit from game stops game music & SFX immediately without leaking into lobby',
        () async {
      final music = _FakeAudioPlayerAdapter();
      final sfx = List.generate(3, (_) => _FakeAudioPlayerAdapter());
      final audio = AudioService.forTesting(
        musicPlayer: music,
        sfxPlayers: sfx,
        sfxTimeout: const Duration(milliseconds: 50),
      );

      await audio.initialize();
      await audio.enterGame();
      expect(audio.currentScene, AudioScene.game);
      expect(audio.currentlyPlayingAsset, AudioService.gameMusicAsset);

      await audio.playCardPlace();
      await audio.flushSfxQueueForTesting();
      expect(sfx[0].playedAssets, ['audio/card_place.mp3']);

      // Returning to lobby increments SFX epoch and stops game SFX players
      await audio.enterLobby();
      expect(audio.currentScene, AudioScene.lobby);
      expect(audio.currentlyPlayingAsset, AudioService.lobbyMusicAsset);
      expect(sfx[0].calls, contains('stop'));

      // Game SFX called while in lobby must be ignored completely
      final sfxCountBefore =
          sfx.fold<int>(0, (sum, p) => sum + p.playedAssets.length);
      await audio.playCardPlace();
      await audio.playCardCapture();
      await audio.playChkobba();
      await audio.flushSfxQueueForTesting();
      final sfxCountAfter =
          sfx.fold<int>(0, (sum, p) => sum + p.playedAssets.length);
      expect(sfxCountAfter, sfxCountBefore);

      // stopGameAudio when in game stops playback and clears scene
      await audio.enterGame();
      await audio.stopGameAudio();
      expect(audio.currentScene, AudioScene.none);
      expect(audio.currentlyPlayingAsset, isNull);

      audio.dispose();
    });

    test(
        'hung SFX playback times out safely without blocking subsequent pooled SFX',
        () async {
      final music = _FakeAudioPlayerAdapter();
      final sfx = List.generate(3, (_) => _FakeAudioPlayerAdapter());
      final audio = AudioService.forTesting(
        musicPlayer: music,
        sfxPlayers: sfx,
        sfxTimeout: const Duration(milliseconds: 30),
      );

      await audio.initialize();
      await audio.enterGame();

      // Slot 0 hangs until timeout
      sfx[0].hangNextPlay = true;
      await audio.playCardPlace();
      // Slot 1 & Slot 2 handle subsequent SFX smoothly via round-robin pool
      await audio.playCardCapture();
      await audio.playChkobba();

      await audio.flushSfxQueueForTesting();
      expect(sfx[1].playedAssets, ['audio/card_capture.mp3']);
      expect(sfx[2].playedAssets, ['audio/chkoba_man.mp3']);

      // Switching voice gender routes Chkobba & El Haya to female clips
      audio.setVoiceGender('female');
      await audio.playChkobba();
      await audio.playElHaya();
      await audio.flushSfxQueueForTesting();
      expect(sfx[0].playedAssets, contains('audio/chkoba_women.mp3'));
      expect(sfx[1].playedAssets, contains('audio/Haya_women.mp3'));

      // Switching back to male routes El Haya to male clip
      audio.setVoiceGender('male');
      await audio.playElHaya();
      await audio.flushSfxQueueForTesting();
      expect(sfx[2].playedAssets, contains('audio/Haya_man.mp3'));

      audio.dispose();
    });

    test('music volume, mute toggle & app pause/resume respect user mute state',
        () async {
      final music = _FakeAudioPlayerAdapter();
      final sfx = List.generate(3, (_) => _FakeAudioPlayerAdapter());
      final audio = AudioService.forTesting(
        musicPlayer: music,
        sfxPlayers: sfx,
        sfxTimeout: const Duration(milliseconds: 50),
      );

      await audio.initialize();
      audio.setMusicVolume(0.35);
      await audio.enterLobby();
      expect(music.lastVolume, closeTo(0.35, 1e-6));

      // App goes background -> pauses, app resumes -> resumes lobby music
      await audio.handleAppLifecycleState(AppLifecycleState.paused);
      expect(audio.currentScene, AudioScene.paused);
      expect(audio.isPausedByLifecycle, isTrue);

      await audio.handleAppLifecycleState(AppLifecycleState.resumed);
      expect(audio.currentScene, AudioScene.lobby);
      expect(music.calls, contains('resume'));

      // If music is disabled by user, pause/resume MUST NOT start music
      audio.setMusicEnabled(false);
      await audio.flushMusicQueueForTesting();
      final playsBeforeResume = music.playedAssets.length;
      await audio.handleAppLifecycleState(AppLifecycleState.paused);
      await audio.handleAppLifecycleState(AppLifecycleState.resumed);
      await audio.flushMusicQueueForTesting();
      expect(music.playedAssets.length, playsBeforeResume);
      expect(audio.currentlyPlayingAsset, isNull);

      // Turning music back on restores target scene track
      audio.setMusicEnabled(true);
      await audio.flushMusicQueueForTesting();
      expect(audio.currentlyPlayingAsset, AudioService.lobbyMusicAsset);

      audio.dispose();
    });
  });
}
