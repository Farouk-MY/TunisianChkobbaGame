import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/constants/app_colors.dart';
import '../../domain/reaction_models.dart';

/// Metadata returned when a native video reaction texture is created.
class ReactionVideoHandle {
  final int textureId;
  final int width;
  final int height;
  final int durationMs;

  const ReactionVideoHandle({
    required this.textureId,
    required this.width,
    required this.height,
    required this.durationMs,
  });

  double get aspectRatio => height > 0 ? width / height : 16 / 9;
}

/// Platform abstraction for native hardware-decoded `.mp4` reaction playback.
abstract class ReactionVideoGateway {
  Future<ReactionVideoHandle?> create({
    required String assetPath,
    required double volume,
  });

  Future<Uint8List?> getThumbnail({
    required String assetPath,
    int timeUs = 1200000,
  });

  Future<bool> replay(int textureId);
  Future<void> setVolume(int textureId, double volume);
  Future<void> disposeTexture(int textureId);

  void registerCallbacks(
    int textureId, {
    required VoidCallback onCompleted,
    VoidCallback? onError,
  });

  void unregisterCallbacks(int textureId);
}

class MethodChannelReactionVideoGateway implements ReactionVideoGateway {
  MethodChannelReactionVideoGateway._() {
    _channel.setMethodCallHandler(_handleNativeCallback);
  }

  static final MethodChannelReactionVideoGateway instance =
      MethodChannelReactionVideoGateway._();

  static const MethodChannel _channel =
      MethodChannel('chkobba_tn/reaction_video');

  final Map<int, VoidCallback> _completionListeners = {};
  final Map<int, VoidCallback> _errorListeners = {};
  final Map<String, Uint8List> _thumbnailMemoryCache = {};

  Future<dynamic> _handleNativeCallback(MethodCall call) async {
    final args = call.arguments;
    final textureId = args is Map ? (args['textureId'] as num?)?.toInt() : null;
    if (textureId == null) return;

    if (call.method == 'onCompleted') {
      _completionListeners[textureId]?.call();
    } else if (call.method == 'onError') {
      _errorListeners[textureId]?.call();
    }
  }

  @override
  Future<ReactionVideoHandle?> create({
    required String assetPath,
    required double volume,
  }) async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>('create', {
        'assetPath': assetPath,
        'volume': volume.clamp(0.0, 1.0),
      });
      if (raw == null) return null;
      final textureId = (raw['textureId'] as num?)?.toInt();
      if (textureId == null) return null;
      return ReactionVideoHandle(
        textureId: textureId,
        width: (raw['width'] as num?)?.toInt() ?? 1280,
        height: (raw['height'] as num?)?.toInt() ?? 720,
        durationMs: (raw['durationMs'] as num?)?.toInt() ?? 10000,
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<Uint8List?> getThumbnail({
    required String assetPath,
    int timeUs = 1200000,
  }) async {
    final cached = _thumbnailMemoryCache[assetPath];
    if (cached != null) return cached;
    try {
      final bytes = await _channel.invokeMethod<Uint8List>('thumbnail', {
        'assetPath': assetPath,
        'timeUs': timeUs,
      });
      if (bytes != null && bytes.isNotEmpty) {
        _thumbnailMemoryCache[assetPath] = bytes;
      }
      return bytes;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<bool> replay(int textureId) async {
    try {
      final ok = await _channel.invokeMethod<bool>('replay', {
        'textureId': textureId,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> setVolume(int textureId, double volume) async {
    try {
      await _channel.invokeMethod<void>('setVolume', {
        'textureId': textureId,
        'volume': volume.clamp(0.0, 1.0),
      });
    } catch (_) {}
  }

  @override
  Future<void> disposeTexture(int textureId) async {
    unregisterCallbacks(textureId);
    try {
      await _channel.invokeMethod<void>('dispose', {
        'textureId': textureId,
      });
    } catch (_) {}
  }

  @override
  void registerCallbacks(
    int textureId, {
    required VoidCallback onCompleted,
    VoidCallback? onError,
  }) {
    _completionListeners[textureId] = onCompleted;
    if (onError != null) {
      _errorListeners[textureId] = onError;
    }
  }

  @override
  void unregisterCallbacks(int textureId) {
    _completionListeners.remove(textureId);
    _errorListeners.remove(textureId);
  }
}

/// Plays a single-shot mascot `.mp4` reaction at its native aspect ratio
/// using Android `TextureRegistry` (`SurfaceProducer` + `MediaPlayer`), with
/// clean replay, completion callback, disposal, and headless-test fallback.
class ReactionVideoPlayer extends StatefulWidget {
  const ReactionVideoPlayer({
    super.key,
    required this.asset,
    required this.eventKey,
    this.width = 164,
    this.muted = false,
    this.volume = 0.8,
    this.onCompleted,
    this.gateway,
  });

  final ReactionAsset asset;
  final String eventKey;
  final double width;
  final bool muted;
  final double volume;
  final VoidCallback? onCompleted;
  final ReactionVideoGateway? gateway;

  /// Maximum simultaneous native hardware video decoders allowed so multiple
  /// concurrent seat reactions never starve mobile MediaCodec resources.
  static const int maxConcurrentDecoders = 2;

  /// Test hook to inspect active native decoder count.
  @visibleForTesting
  static int get debugActiveDecoders => _ReactionVideoPlayerState._activeDecoders;

  /// Test hook to inject a fake [ReactionVideoGateway] in widget tests.
  @visibleForTesting
  static ReactionVideoGateway? debugGatewayOverride;

  static ReactionVideoGateway resolveGateway([ReactionVideoGateway? explicit]) {
    return explicit ??
        debugGatewayOverride ??
        MethodChannelReactionVideoGateway.instance;
  }

  /// Warms up picker preview frames for King `.mp4` assets in the background.
  static Future<void> preloadThumbnails(
    Iterable<String> assetPaths, {
    ReactionVideoGateway? gateway,
  }) async {
    final gw = resolveGateway(gateway);
    for (final path in assetPaths) {
      unawaited(gw.getThumbnail(assetPath: path).catchError((_) => null));
    }
  }

  @override
  State<ReactionVideoPlayer> createState() => _ReactionVideoPlayerState();
}

class _ReactionVideoPlayerState extends State<ReactionVideoPlayer> {
  static int _activeDecoders = 0;

  ReactionVideoGateway get _gateway =>
      ReactionVideoPlayer.resolveGateway(widget.gateway);

  ReactionVideoHandle? _handle;
  bool _ownsDecoderSlot = false;
  bool _fallbackActive = false;
  bool _completedFired = false;
  int _initEpoch = 0;
  Timer? _fallbackCompletionTimer;

  void _releaseDecoderSlot() {
    if (_ownsDecoderSlot) {
      _ownsDecoderSlot = false;
      if (_activeDecoders > 0) {
        _activeDecoders--;
      }
    }
  }

  void _releaseCurrentHandle() {
    final prevHandle = _handle;
    _handle = null;
    if (prevHandle != null) {
      unawaited(_gateway.disposeTexture(prevHandle.textureId));
    }
    _releaseDecoderSlot();
  }

  @override
  void initState() {
    super.initState();
    unawaited(_startPlayback());
  }

  @override
  void didUpdateWidget(covariant ReactionVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.asset.assetPath != widget.asset.assetPath ||
        oldWidget.eventKey != widget.eventKey) {
      if (oldWidget.asset.assetPath == widget.asset.assetPath &&
          _handle != null &&
          !_fallbackActive) {
        _completedFired = false;
        unawaited(_replayCurrentTexture());
      } else {
        unawaited(_startPlayback());
      }
    } else if (oldWidget.muted != widget.muted ||
        oldWidget.volume != widget.volume) {
      final id = _handle?.textureId;
      if (id != null) {
        unawaited(_gateway.setVolume(id, widget.muted ? 0.0 : widget.volume));
      }
    }
  }

  Future<void> _replayCurrentTexture() async {
    final handle = _handle;
    if (handle == null) {
      await _startPlayback();
      return;
    }
    final ok = await _gateway.replay(handle.textureId);
    if (!ok && mounted) {
      await _startPlayback();
    }
  }

  Future<void> _startPlayback() async {
    final epoch = ++_initEpoch;
    _completedFired = false;
    _fallbackCompletionTimer?.cancel();
    _fallbackCompletionTimer = null;

    _releaseCurrentHandle();

    if (_activeDecoders >= ReactionVideoPlayer.maxConcurrentDecoders) {
      if (mounted) {
        setState(() {
          _handle = null;
          _fallbackActive = true;
        });
      }
      _fallbackCompletionTimer = Timer(
        Duration(milliseconds: widget.asset.durationMs),
        _notifyCompletedOnce,
      );
      return;
    }

    _ownsDecoderSlot = true;
    _activeDecoders++;

    final handle = await _gateway.create(
      assetPath: widget.asset.assetPath,
      volume: widget.muted ? 0.0 : widget.volume,
    );

    if (!mounted || epoch != _initEpoch) {
      if (handle != null) {
        unawaited(_gateway.disposeTexture(handle.textureId));
      }
      _releaseDecoderSlot();
      return;
    }

    if (handle == null) {
      _releaseDecoderSlot();
      setState(() {
        _handle = null;
        _fallbackActive = true;
      });
      _fallbackCompletionTimer = Timer(
        Duration(milliseconds: widget.asset.durationMs),
        _notifyCompletedOnce,
      );
      return;
    }

    _gateway.registerCallbacks(
      handle.textureId,
      onCompleted: () {
        if (!mounted || epoch != _initEpoch) return;
        _notifyCompletedOnce();
      },
      onError: () {
        if (!mounted || epoch != _initEpoch) return;
        _releaseCurrentHandle();
        setState(() {
          _handle = null;
          _fallbackActive = true;
        });
      },
    );

    setState(() {
      _handle = handle;
      _fallbackActive = false;
    });
  }

  void _notifyCompletedOnce() {
    if (_completedFired) return;
    _completedFired = true;
    widget.onCompleted?.call();
  }

  @override
  void dispose() {
    _initEpoch++;
    _fallbackCompletionTimer?.cancel();
    _fallbackCompletionTimer = null;
    _releaseCurrentHandle();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final aspect = _handle?.aspectRatio ?? widget.asset.aspectRatio;
    return SizedBox(
      width: widget.width,
      child: AspectRatio(
        aspectRatio: aspect,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: DecoratedBox(
            decoration: const BoxDecoration(color: Color(0xFF140812)),
            child: _handle != null
                ? FittedBox(
                    fit: BoxFit.contain,
                    child: SizedBox(
                      width: math.max(1.0, _handle!.width.toDouble()),
                      height: math.max(1.0, _handle!.height.toDouble()),
                      child: Texture(
                        key: ValueKey('reaction_video_tex_${_handle!.textureId}'),
                        textureId: _handle!.textureId,
                        filterQuality: FilterQuality.medium,
                      ),
                    ),
                  )
                : _buildPlaceholder(isFallback: _fallbackActive),
          ),
        ),
      ),
    );
  }

  Widget _buildPlaceholder({required bool isFallback}) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3A1026), Color(0xFF1B0914)],
        ),
      ),
      child: Center(
        child: isFallback
            ? Text(
                widget.asset.semanticFallbackEmoji,
                style: const TextStyle(fontSize: 34),
              )
            : const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: AppColors.gold,
                ),
              ),
      ),
    );
  }
}

/// Displays a crisp aspect-preserving preview frame extracted from an `.mp4`
/// reaction inside the reaction picker without creating live video decoders.
class ReactionVideoThumbnail extends StatefulWidget {
  const ReactionVideoThumbnail({
    super.key,
    required this.asset,
    this.width = 76,
    this.gateway,
  });

  final ReactionAsset asset;
  final double width;
  final ReactionVideoGateway? gateway;

  @override
  State<ReactionVideoThumbnail> createState() => _ReactionVideoThumbnailState();
}

class _ReactionVideoThumbnailState extends State<ReactionVideoThumbnail> {
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didUpdateWidget(covariant ReactionVideoThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.asset.assetPath != widget.asset.assetPath) {
      _bytes = null;
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    final gw = ReactionVideoPlayer.resolveGateway(widget.gateway);
    final data = await gw.getThumbnail(assetPath: widget.asset.assetPath);
    if (!mounted) return;
    if (data != null && data.isNotEmpty) {
      setState(() => _bytes = data);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.width,
      child: AspectRatio(
        aspectRatio: widget.asset.aspectRatio,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Stack(
            fit: StackFit.expand,
            children: [
              const DecoratedBox(
                decoration: BoxDecoration(color: Color(0xFF1B0914)),
              ),
              if (_bytes != null)
                Image.memory(
                  _bytes!,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                )
              else
                Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF4A152C), Color(0xFF1F0A17)],
                    ),
                  ),
                  child: Center(
                    child: Text(
                      widget.asset.semanticFallbackEmoji,
                      style: const TextStyle(fontSize: 22),
                    ),
                  ),
                ),
              Positioned(
                right: 4,
                bottom: 4,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: Colors.black.withAlpha(155),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.play_arrow_rounded,
                    size: 12,
                    color: AppColors.gold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
