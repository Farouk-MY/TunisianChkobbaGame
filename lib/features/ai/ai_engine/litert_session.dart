import 'dart:typed_data';

import 'package:flutter_litert/flutter_litert.dart' show TensorType;

import 'litert_session_web.dart'
    if (dart.library.io) 'litert_session_native.dart' as impl;

/// Platform-abstracted active LiteRT interpreter session.
///
/// Uses `package:flutter_litert/native.dart` (`Interpreter.fromBuffer`,
/// `XNNPackDelegate`, `IsolateInterpreter`, `hasActiveDelegate`) on native
/// platforms and `package:flutter_litert/flutter_litert.dart` (`Interpreter.fromBytes`)
/// on web.
abstract class LiteRtSession {
  bool get xnnpackActive;
  bool get isolateActive;
  List<int> get inputShape;
  TensorType get inputType;
  List<int> get outputShape;
  TensorType get outputType;
  int get lastInferenceDurationMicroseconds;

  Future<void> run(Float32List input, Float32List output);
  Future<void> close();
}

Future<LiteRtSession> openLiteRtSession({
  required Uint8List modelBytes,
  required int numThreads,
  required bool useXnnpack,
  required bool useIsolate,
}) {
  return impl.openPlatformLiteRtSession(
    modelBytes: modelBytes,
    numThreads: numThreads,
    useXnnpack: useXnnpack,
    useIsolate: useIsolate,
  );
}
