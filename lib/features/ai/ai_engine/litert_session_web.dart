import 'dart:typed_data';

import 'package:flutter_litert/flutter_litert.dart';

import 'litert_session.dart';

Future<LiteRtSession> openPlatformLiteRtSession({
  required Uint8List modelBytes,
  required int numThreads,
  required bool useXnnpack,
  required bool useIsolate,
}) async {
  final options = InterpreterOptions()..threads = numThreads;
  Interpreter? interpreter;
  try {
    interpreter = await Interpreter.fromBytes(
      modelBytes,
      options: options,
    );
    final inputTensors = interpreter.getInputTensors();
    final outputTensors = interpreter.getOutputTensors();
    if (inputTensors.length != 1 || outputTensors.length != 1) {
      interpreter.close();
      throw StateError(
        'Incompatible LiteRT tensor count: expected 1 input and 1 output, '
        'found ${inputTensors.length} inputs and ${outputTensors.length} outputs.',
      );
    }

    return _WebLiteRtSession(
      interpreter: interpreter,
      inputShape: List<int>.unmodifiable(inputTensors.first.shape),
      inputType: inputTensors.first.type,
      outputShape: List<int>.unmodifiable(outputTensors.first.shape),
      outputType: outputTensors.first.type,
    );
  } catch (_) {
    interpreter?.close();
    rethrow;
  } finally {
    options.delete();
  }
}

class _WebLiteRtSession implements LiteRtSession {
  Interpreter? _interpreter;

  @override
  bool get xnnpackActive => false;

  @override
  bool get isolateActive => false;

  @override
  final List<int> inputShape;

  @override
  final TensorType inputType;

  @override
  final List<int> outputShape;

  @override
  final TensorType outputType;

  @override
  int get lastInferenceDurationMicroseconds =>
      _interpreter?.lastInferenceDurationMicroseconds ?? 0;

  _WebLiteRtSession({
    required Interpreter interpreter,
    required this.inputShape,
    required this.inputType,
    required this.outputShape,
    required this.outputType,
  }) : _interpreter = interpreter;

  @override
  Future<void> run(Float32List input, Float32List output) async {
    final interpreter = _interpreter;
    if (interpreter == null) {
      throw StateError('Web LiteRT session is closed.');
    }
    interpreter.run(input.buffer.asUint8List(), output.buffer);
  }

  @override
  Future<void> close() async {
    _interpreter?.close();
    _interpreter = null;
  }
}
