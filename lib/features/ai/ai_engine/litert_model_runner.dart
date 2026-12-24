import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_litert/flutter_litert.dart' show TensorType;

import 'chkobba_feature_encoder.dart';
import 'chkobba_model_runner.dart';
import 'litert_session.dart';

/// On-device LiteRT inference runner backed by `package:flutter_litert`.
///
/// Loads the bundled FP16 `.tflite` Chkobba candidate value network once via
/// [TfliteAssetVerifier], creates an interpreter with optional `XNNPackDelegate`
/// CPU acceleration, validates exact `[1, 160]` float32 input and `[1, 1]`
/// float32 output tensor contracts at initialization, and pre-allocates
/// reusable typed buffers for low-overhead scoring.
///
/// If asset verification, native runtime loading, interpreter creation, or
/// tensor-schema validation fails, [LiteRtModelRunner] degrades safely with
/// `isLoaded == false`, `runtimeBackend == 'fallback_tactical'`, and a
/// diagnostic [loadError] so [AIPlayer] falls back cleanly without crashing or
/// misreporting active LiteRT inference.
class LiteRtModelRunner implements ChkobbaModelRunner {
  static const int expectedInputDim = ChkobbaFeatureEncoder.featureDim;
  static const List<int> expectedInputShape = [1, expectedInputDim];
  static const List<int> expectedOutputShape = [1, 1];

  final AssetBundle? _assetBundle;
  final int numThreads;
  final bool useXnnpack;
  final bool useIsolate;

  LiteRtSession? _session;

  Future<void>? _initFuture;
  bool _loaded = false;
  bool _disposed = false;
  String? _loadError;
  String _runtimeBackend = 'uninitialized';

  int? _lastLoadDurationMicroseconds;
  int? _lastInferenceDurationMicroseconds;
  List<int>? _inputShape;
  List<int>? _outputShape;
  TensorType? _inputType;
  TensorType? _outputType;

  // Reusable flat typed buffers aligned with [1, 160] -> [1, 1] float32.
  final Float32List _inputBuffer = Float32List(expectedInputDim);
  final Float32List _outputBuffer = Float32List(1);

  LiteRtModelRunner({
    AssetBundle? assetBundle,
    int numThreads = 2,
    this.useXnnpack = true,
    this.useIsolate = false,
  })  : _assetBundle = assetBundle,
        numThreads = numThreads < 1 ? 1 : numThreads;

  @override
  bool get isLoaded => _loaded && !_disposed;

  @override
  String get runtimeBackend => _runtimeBackend;

  @override
  String? get loadError => _loadError;

  List<int>? get inputShape => _inputShape;

  List<int>? get outputShape => _outputShape;

  TensorType? get inputType => _inputType;

  TensorType? get outputType => _outputType;

  int? get lastLoadDurationMicroseconds => _lastLoadDurationMicroseconds;

  int? get lastInferenceDurationMicroseconds =>
      _lastInferenceDurationMicroseconds;

  @override
  Future<void> initialize({
    String assetPath = ChkobbaModelRunner.defaultModelAssetPath,
  }) {
    if (_disposed) {
      _loaded = false;
      _runtimeBackend = 'disposed';
      _loadError = 'LiteRtModelRunner has already been disposed.';
      return Future<void>.value();
    }
    if (_loaded && _session != null) {
      return Future<void>.value();
    }
    return _initFuture ??= _performInitialize(assetPath).whenComplete(() {
      _initFuture = null;
    });
  }

  Future<void> _performInitialize(String assetPath) async {
    final stopwatch = Stopwatch()..start();
    LiteRtSession? session;

    try {
      final verified = await TfliteAssetVerifier.loadAndVerifyAsset(
        assetPath,
        bundle: _assetBundle,
      );
      if (!verified.verification.isValid || verified.bytes == null) {
        _markFallback(
          verified.verification.error ??
              'Unable to verify TFLite model asset "$assetPath".',
        );
        return;
      }
      if (_disposed) {
        _runtimeBackend = 'disposed';
        return;
      }

      session = await openLiteRtSession(
        modelBytes: verified.bytes!,
        numThreads: numThreads,
        useXnnpack: useXnnpack,
        useIsolate: useIsolate,
      );

      if (_disposed) {
        await session.close();
        _runtimeBackend = 'disposed';
        return;
      }

      final schemaError = _validateTensorContract(session);
      if (schemaError != null) {
        await session.close();
        _markFallback(schemaError);
        return;
      }

      _session = session;
      _loaded = true;
      _loadError = null;
      _lastLoadDurationMicroseconds = stopwatch.elapsedMicroseconds;
      _runtimeBackend = _resolveBackendName(session);
    } catch (error) {
      await session?.close();
      _markFallback('LiteRT initialization failed: $error');
    }
  }

  String _resolveBackendName(LiteRtSession session) {
    if (kIsWeb) {
      return 'litert_web_wasm';
    }
    if (session.isolateActive) {
      return session.xnnpackActive
          ? 'litert_xnnpack_isolate'
          : 'litert_cpu_isolate';
    }
    return session.xnnpackActive ? 'litert_xnnpack' : 'litert_cpu';
  }

  String? _validateTensorContract(LiteRtSession session) {
    _inputShape = List<int>.unmodifiable(session.inputShape);
    _outputShape = List<int>.unmodifiable(session.outputShape);
    _inputType = session.inputType;
    _outputType = session.outputType;

    if (!listEquals(session.inputShape, expectedInputShape)) {
      return 'Incompatible LiteRT input shape: expected $expectedInputShape, '
          'found ${session.inputShape}.';
    }
    if (session.inputType != TensorType.float32) {
      return 'Incompatible LiteRT input type: expected ${TensorType.float32}, '
          'found ${session.inputType}.';
    }
    if (!listEquals(session.outputShape, expectedOutputShape)) {
      return 'Incompatible LiteRT output shape: expected $expectedOutputShape, '
          'found ${session.outputShape}.';
    }
    if (session.outputType != TensorType.float32) {
      return 'Incompatible LiteRT output type: expected ${TensorType.float32}, '
          'found ${session.outputType}.';
    }
    return null;
  }

  void _markFallback(String reason) {
    _session = null;
    _loaded = false;
    _loadError = reason;
    _runtimeBackend = 'fallback_tactical';
  }

  @override
  Future<List<double>> scoreCandidates(List<Float32List> featureBatch) async {
    if (_disposed) {
      throw StateError('LiteRtModelRunner has been disposed.');
    }
    final session = _session;
    if (!isLoaded || session == null) {
      throw StateError(
        _loadError ?? 'LiteRtModelRunner must be initialized before inference.',
      );
    }
    if (featureBatch.isEmpty) {
      return const <double>[];
    }

    final scores =
        List<double>.filled(featureBatch.length, 0.0, growable: false);

    for (var i = 0; i < featureBatch.length; i++) {
      final vector = featureBatch[i];
      if (vector.length != expectedInputDim) {
        throw ArgumentError.value(
          vector.length,
          'featureBatch[$i].length',
          'Expected feature length $expectedInputDim.',
        );
      }

      _inputBuffer.setAll(0, vector);
      _outputBuffer[0] = double.nan;

      await session.run(_inputBuffer, _outputBuffer);

      final score = _outputBuffer[0];
      if (!score.isFinite) {
        throw StateError('LiteRT inference returned non-finite score: $score');
      }
      scores[i] = score;
    }

    _lastInferenceDurationMicroseconds =
        session.lastInferenceDurationMicroseconds;

    return scores;
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _loaded = false;
    _runtimeBackend = 'disposed';

    final session = _session;
    _session = null;
    await session?.close();
  }
}
