import 'dart:async';
import 'dart:collection';
import 'package:flutter/widgets.dart';
import '../../../../core/services/audio_service.dart';
import '../../../reactions/domain/reaction_models.dart';
import '../../domain/entities/card.dart' as game_card;

/// Distinct special gameplay audiovisual event types.
enum SpecialEventKind {
  chkobba,
  hayya,
}

/// Authoritative gameplay event payload driving a synchronized voice + visual
/// celebration sequence.
class SpecialEventPayload {
  final String eventId;
  final SpecialEventKind kind;
  final MascotCharacter character;
  final bool isPositiveForLocal;
  final String actorName;
  final game_card.Card? playedCard;
  final List<game_card.Card> capturedCards;
  final Alignment originAlignment;

  const SpecialEventPayload({
    required this.eventId,
    required this.kind,
    required this.character,
    required this.isPositiveForLocal,
    required this.actorName,
    this.playedCard,
    this.capturedCards = const [],
    this.originAlignment = const Alignment(0.0, 0.14),
  });
}

/// Centralized base audio-visual synchronization controller.
///
/// Guarantees:
/// - Reads actual audio file duration via [AudioService.resolveVoiceAssetDuration]
///   and configures [animationController.duration] to match it 1:1.
/// - Starts voice playback and animation simultaneously in the same frame.
/// - Re-anchors animation progress when OS audio position drifts beyond 95 ms.
/// - Waits for natural completion without speeding up, slowing down, or cutting
///   off the spoken recording.
/// - Stops voice audio and disposes animations cleanly on interruption/exit.
abstract class SpecialAudioVisualController extends ChangeNotifier {
  SpecialAudioVisualController({
    required TickerProvider vsync,
    required this.audioService,
    this.gameOnlyAudio = true,
  }) : animationController = AnimationController(vsync: vsync);

  final AudioService audioService;
  final AnimationController animationController;
  final bool gameOnlyAudio;

  SpecialEventKind get kind;
  HapticFeedbackType get hapticType;

  /// Resolves the exact voice asset path for [character] (King -> male, Queen -> female).
  String assetPathFor(MascotCharacter character);

  SpecialEventPayload? _activePayload;
  String? _activeAudioAsset;
  Duration? _activeDuration;
  bool _isPlaying = false;
  bool _disposed = false;
  int _runToken = 0;

  StreamSubscription<Duration>? _posSub;
  StreamSubscription<void>? _completeSub;
  Timer? _completionGuardTimer;

  SpecialEventPayload? get activePayload => _activePayload;
  String? get activeAudioAsset => _activeAudioAsset;
  Duration? get activeDuration => _activeDuration;
  bool get isPlaying => _isPlaying;
  Animation<double> get progress => animationController;

  /// Preloads the recording for [character] and returns its exact actual duration.
  Future<Duration> preload(MascotCharacter character) {
    return audioService.resolveVoiceAssetDuration(assetPathFor(character));
  }

  /// Preloads both King and Queen recordings for this special event.
  Future<void> preloadBothCharacters() async {
    await preload(MascotCharacter.king);
    await preload(MascotCharacter.queen);
  }

  /// Executes the synchronized voice + visual sequence for [payload].
  Future<void> trigger(SpecialEventPayload payload) async {
    if (_disposed) return;
    assert(payload.kind == kind);

    final token = ++_runToken;
    _cancelSubscriptions();

    final assetPath = assetPathFor(payload.character);
    final actualDuration = await audioService.resolveVoiceAssetDuration(
      assetPath,
    );
    if (_disposed || token != _runToken) return;

    animationController.stop();
    animationController.duration = actualDuration;
    animationController.value = 0.0;

    _activePayload = payload;
    _activeAudioAsset = assetPath;
    _activeDuration = actualDuration;
    _isPlaying = true;
    notifyListeners();

    final audioDone = Completer<void>();
    var audioStarted = false;

    _completeSub = audioService.onVoiceComplete.listen((_) {
      if (!audioDone.isCompleted) {
        audioDone.complete();
      }
    });

    _posSub = audioService.onVoicePositionChanged.listen((position) {
      if (_disposed || token != _runToken || !audioStarted) return;
      final totalMs = actualDuration.inMilliseconds;
      if (totalMs <= 0) return;

      final posMs = position.inMilliseconds;
      if (posMs >= totalMs) {
        if (!audioDone.isCompleted) {
          audioDone.complete();
        }
        return;
      }

      final animMs = (animationController.value * totalMs).round();
      if ((posMs - animMs).abs() > 95) {
        final normalized = (posMs / totalMs).clamp(0.0, 0.995);
        final remaining = Duration(
          milliseconds: (totalMs - posMs).clamp(16, totalMs),
        );
        animationController.value = normalized;
        unawaited(
          animationController
              .animateTo(1.0, duration: remaining)
              .catchError((_) {}),
        );
      }
    });

    // Simultaneous start: launch animation ticker and voice playback together.
    final animFuture = animationController.forward(from: 0.0).catchError((_) {});
    final voiceFuture = audioService.playSpecialVoiceAsset(
      assetPath,
      gameOnly: gameOnlyAudio,
      haptic: hapticType,
    );

    audioStarted = await voiceFuture;
    if (_disposed || token != _runToken) return;

    await animFuture;
    if (_disposed || token != _runToken) return;

    // Never truncate the final spoken syllable if audio finishes slightly after
    // the visual ticker; bound waiting cleanly so gameplay can never stall.
    if (audioStarted && !audioDone.isCompleted) {
      final guard = Completer<void>();
      _completionGuardTimer = Timer(const Duration(milliseconds: 260), () {
        if (!guard.isCompleted) guard.complete();
      });
      await Future.any<void>([audioDone.future, guard.future]);
    }

    if (_disposed || token != _runToken) return;

    _cancelSubscriptions();
    _isPlaying = false;
    _activePayload = null;
    notifyListeners();
  }

  /// Immediately stops the visual animation and active voice recording.
  Future<void> stopAndReset({bool stopAudio = true}) async {
    _runToken++;
    _cancelSubscriptions();
    if (!_disposed) {
      animationController.stop();
      animationController.reset();
    }
    final wasPlaying = _isPlaying;
    _isPlaying = false;
    _activePayload = null;
    if (stopAudio && wasPlaying) {
      await audioService.stopSpecialVoice();
    }
    if (!_disposed && wasPlaying) {
      notifyListeners();
    }
  }

  void _cancelSubscriptions() {
    _completionGuardTimer?.cancel();
    _completionGuardTimer = null;
    unawaited(_posSub?.cancel());
    _posSub = null;
    unawaited(_completeSub?.cancel());
    _completeSub = null;
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _runToken++;
    _cancelSubscriptions();
    if (_isPlaying) {
      unawaited(audioService.stopSpecialVoice());
    }
    _isPlaying = false;
    _activePayload = null;
    animationController.dispose();
    super.dispose();
  }
}

/// Synchronized audiovisual controller for **CHKOBBA** ("شْكُبَّاااااا!").
///
/// - King (`MascotCharacter.king`)  → `audio/chkoba_man.mp3`
/// - Queen (`MascotCharacter.queen`) → `audio/chkoba_women.mp3`
class ChkobbaAudioVisualController extends SpecialAudioVisualController {
  ChkobbaAudioVisualController({
    required super.vsync,
    required super.audioService,
    super.gameOnlyAudio = true,
  });

  @override
  SpecialEventKind get kind => SpecialEventKind.chkobba;

  @override
  HapticFeedbackType get hapticType => HapticFeedbackType.heavy;

  @override
  String assetPathFor(MascotCharacter character) =>
      AudioService.voiceAssetFor(
        isChkobba: true,
        isFemale: character == MascotCharacter.queen,
      );
}

/// Synchronized audiovisual controller for **HAYYA** ("الحَيَّـــــــة!", 7♦).
///
/// - King (`MascotCharacter.king`)  → `audio/Haya_man.mp3`
/// - Queen (`MascotCharacter.queen`) → `audio/Haya_women.mp3`
class HayyaAudioVisualController extends SpecialAudioVisualController {
  HayyaAudioVisualController({
    required super.vsync,
    required super.audioService,
    super.gameOnlyAudio = true,
  });

  @override
  SpecialEventKind get kind => SpecialEventKind.hayya;

  @override
  HapticFeedbackType get hapticType => HapticFeedbackType.medium;

  @override
  String assetPathFor(MascotCharacter character) =>
      AudioService.voiceAssetFor(
        isChkobba: false,
        isFemale: character == MascotCharacter.queen,
      );
}

/// Serializes Chkobba and Hayya audiovisual sequences so two voices NEVER
/// overlap, deduplicates repeated UI rebuilds by `eventId`, and coordinates
/// timer/AI pauses cleanly across offline and online gameplay screens.
class GameplaySpecialEventCoordinator extends ChangeNotifier {
  GameplaySpecialEventCoordinator({
    required TickerProvider vsync,
    required AudioService audioService,
    this.onSequenceStarted,
    this.onAllSequencesIdle,
    this.interEventGap = const Duration(milliseconds: 100),
    this.gameOnlyAudio = true,
  })  : chkobbaController = ChkobbaAudioVisualController(
          vsync: vsync,
          audioService: audioService,
          gameOnlyAudio: gameOnlyAudio,
        ),
        hayyaController = HayyaAudioVisualController(
          vsync: vsync,
          audioService: audioService,
          gameOnlyAudio: gameOnlyAudio,
        ) {
    chkobbaController.addListener(_onChildChanged);
    hayyaController.addListener(_onChildChanged);
  }

  final ChkobbaAudioVisualController chkobbaController;
  final HayyaAudioVisualController hayyaController;
  final VoidCallback? onSequenceStarted;
  final VoidCallback? onAllSequencesIdle;
  final Duration interEventGap;
  final bool gameOnlyAudio;

  final Queue<SpecialEventPayload> _queue = Queue<SpecialEventPayload>();
  final LinkedHashSet<String> _seenEventIds = LinkedHashSet<String>();
  static const int _maxSeenIds = 64;

  SpecialAudioVisualController? _activeController;
  bool _isDraining = false;
  bool _disposed = false;
  int _queueEpoch = 0;

  bool get isPlaying =>
      _isDraining ||
      chkobbaController.isPlaying ||
      hayyaController.isPlaying;

  SpecialEventPayload? get activeEvent => _activeController?.activePayload;
  Animation<double>? get activeAnimation => _activeController?.progress;
  Duration? get activeDuration => _activeController?.activeDuration;
  String? get activeAudioAsset => _activeController?.activeAudioAsset;
  int get pendingCount => _queue.length;

  /// Preloads all 4 ElevenLabs voice recordings (King & Queen for Chkobba & Hayya).
  Future<void> preloadAll() async {
    if (_disposed) return;
    await chkobbaController.preloadBothCharacters();
    await hayyaController.preloadBothCharacters();
  }

  /// Enqueues [payload] if its `eventId` has not already been triggered in this
  /// session. Returns `true` if accepted, `false` if deduplicated or disposed.
  bool enqueue(SpecialEventPayload payload) {
    if (_disposed) return false;
    if (_seenEventIds.contains(payload.eventId)) return false;

    _seenEventIds.add(payload.eventId);
    while (_seenEventIds.length > _maxSeenIds) {
      _seenEventIds.remove(_seenEventIds.first);
    }

    // Keep queue bounded if an unusual burst of events arrives
    if (_queue.length >= 3) {
      _queue.removeFirst();
    }
    _queue.addLast(payload);

    if (!_isDraining) {
      unawaited(_drainQueue());
    }
    return true;
  }

  Future<void> _drainQueue() async {
    if (_disposed || _isDraining) return;
    _isDraining = true;
    final epoch = ++_queueEpoch;
    onSequenceStarted?.call();
    notifyListeners();

    try {
      while (!_disposed && epoch == _queueEpoch && _queue.isNotEmpty) {
        final next = _queue.removeFirst();
        final controller = next.kind == SpecialEventKind.chkobba
            ? chkobbaController
            : hayyaController;
        _activeController = controller;
        notifyListeners();

        await controller.trigger(next);
        if (_disposed || epoch != _queueEpoch) break;

        _activeController = null;
        notifyListeners();

        if (_queue.isNotEmpty && interEventGap > Duration.zero) {
          await Future<void>.delayed(interEventGap);
        }
      }
    } finally {
      if (epoch == _queueEpoch) {
        _activeController = null;
        _isDraining = false;
        if (!_disposed) {
          notifyListeners();
          onAllSequencesIdle?.call();
        }
      }
    }
  }

  /// Clears deduplication history when starting a brand-new match session.
  void resetSessionHistory() {
    _seenEventIds.clear();
  }

  /// Immediately cancels all pending and active special-event animations & audio.
  Future<void> cancelAll({bool stopAudio = true}) async {
    _queueEpoch++;
    _queue.clear();
    final wasActive = _isDraining || _activeController != null;
    _isDraining = false;
    _activeController = null;
    await chkobbaController.stopAndReset(stopAudio: stopAudio);
    await hayyaController.stopAndReset(stopAudio: stopAudio);
    if (!_disposed && wasActive) {
      notifyListeners();
      onAllSequencesIdle?.call();
    }
  }

  void _onChildChanged() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _queueEpoch++;
    _queue.clear();
    _activeController = null;
    chkobbaController.removeListener(_onChildChanged);
    hayyaController.removeListener(_onChildChanged);
    chkobbaController.dispose();
    hayyaController.dispose();
    super.dispose();
  }
}
