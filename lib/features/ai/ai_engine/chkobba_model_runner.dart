import 'dart:typed_data';

import 'package:flutter/services.dart';

/// Runtime abstraction decoupling Chkobba AI decision logic from LiteRT FFI.
///
/// Allows clean unit testing with deterministic/mock runners, graceful fallback
/// if `.tflite` initialization fails, and seamless plug-in of `flutter_litert`
/// (`Interpreter` + `XNNPackDelegate`).
abstract class ChkobbaModelRunner {
  /// Default bundled LiteRT model asset path.
  static const String defaultModelAssetPath =
      'assets/models/chkobba_ai_v1.tflite';

  /// Whether a native model interpreter is ready to run inference.
  bool get isLoaded;

  /// Diagnostic identifier (`'litert_xnnpack'`, `'fallback_tactical'`, `'mock'`, etc.).
  String get runtimeBackend;

  /// Human-readable reason if model initialization failed or fell back.
  String? get loadError;

  /// Initialize interpreter once from Flutter asset bundle. Never throw uncaught
  /// errors to gameplay callers — set [isLoaded]=false and populate [loadError].
  Future<void> initialize({String assetPath = defaultModelAssetPath});

  /// Score a batch of `float32[160]` candidate vectors, returning one finite
  /// scalar utility per candidate.
  Future<List<double>> scoreCandidates(List<Float32List> featureBatch);

  /// Release native interpreter / delegate memory safely.
  Future<void> dispose();
}

/// Result of verifying a bundled `.tflite` FlatBuffer payload.
class TfliteAssetVerification {
  final bool isValid;
  final int byteLength;
  final String fileIdentifier;
  final String? error;

  const TfliteAssetVerification({
    required this.isValid,
    required this.byteLength,
    required this.fileIdentifier,
    this.error,
  });
}

/// Validates `.tflite` FlatBuffer payload integrity cleanly without native FFI.
///
/// FlatBuffer `.tflite` schemas store ASCII `'TFL3'` at byte offsets `4..7`.
class TfliteAssetVerifier {
  static const String expectedFileIdentifier = 'TFL3';
  static const int minValidBytes = 64;

  static TfliteAssetVerification verifyBytes(Uint8List bytes) {
    if (bytes.length < minValidBytes) {
      return TfliteAssetVerification(
        isValid: false,
        byteLength: bytes.length,
        fileIdentifier: '',
        error:
            'Asset too small (${bytes.length} bytes) to be a valid .tflite FlatBuffer',
      );
    }

    final identifier = String.fromCharCodes(bytes.sublist(4, 8));
    if (identifier != expectedFileIdentifier) {
      return TfliteAssetVerification(
        isValid: false,
        byteLength: bytes.length,
        fileIdentifier: identifier,
        error: 'Invalid TFLite FlatBuffer file identifier: "$identifier"',
      );
    }

    return TfliteAssetVerification(
      isValid: true,
      byteLength: bytes.length,
      fileIdentifier: identifier,
    );
  }

  /// Safely load and verify a `.tflite` asset from [AssetBundle].
  static Future<({Uint8List? bytes, TfliteAssetVerification verification})>
      loadAndVerifyAsset(
    String assetPath, {
    AssetBundle? bundle,
  }) async {
    try {
      final data = await (bundle ?? rootBundle).load(assetPath);
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      final check = verifyBytes(bytes);
      return (bytes: check.isValid ? bytes : null, verification: check);
    } catch (e) {
      return (
        bytes: null,
        verification: TfliteAssetVerification(
          isValid: false,
          byteLength: 0,
          fileIdentifier: '',
          error: 'Failed to load asset "$assetPath": $e',
        ),
      );
    }
  }
}

/// Safe fallback runner used when `flutter_litert` native dependency is not
/// yet linked or fails runtime asset loading.
///
/// Loads & verifies the `.tflite` bundle header so asset integrity checks stay
/// exercised, while reporting [isLoaded]=false until the `flutter_litert`
/// backend is resolved in an environment with `pub.dev` access.
class UnlinkedLiteRtModelRunner implements ChkobbaModelRunner {
  final AssetBundle? assetBundle;

  bool _loaded = false;
  String? _loadError;
  TfliteAssetVerification? _lastVerification;

  UnlinkedLiteRtModelRunner({this.assetBundle});

  TfliteAssetVerification? get lastVerification => _lastVerification;

  @override
  bool get isLoaded => _loaded;

  @override
  String get runtimeBackend =>
      _loaded ? 'litert_xnnpack' : 'fallback_tactical_unlinked';

  @override
  String? get loadError => _loadError;

  @override
  Future<void> initialize({
    String assetPath = ChkobbaModelRunner.defaultModelAssetPath,
  }) async {
    final result = await TfliteAssetVerifier.loadAndVerifyAsset(
      assetPath,
      bundle: assetBundle,
    );
    _lastVerification = result.verification;
    _loaded = false;
    if (!result.verification.isValid) {
      _loadError = result.verification.error;
    } else {
      _loadError =
          'Verified valid TFL3 asset (${result.verification.byteLength} bytes); '
          'flutter_litert package dependency not yet resolved in offline/TLS sandbox.';
    }
  }

  @override
  Future<List<double>> scoreCandidates(List<Float32List> featureBatch) async {
    throw StateError(
      'Native LiteRT interpreter unavailable: ${_loadError ?? "not initialized"}',
    );
  }

  @override
  Future<void> dispose() async {
    _loaded = false;
  }
}
