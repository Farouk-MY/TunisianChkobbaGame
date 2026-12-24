import 'dart:typed_data';

import 'package:flutter_litert/native.dart';

import 'litert_session.dart';

Future<LiteRtSession> openPlatformLiteRtSession({
  required Uint8List modelBytes,
  required int numThreads,
  required bool useXnnpack,
  required bool useIsolate,
}) async {
  Interpreter? interpreter;
  IsolateInterpreter? isolateInterpreter;
  XNNPackDelegate? delegate;
  InterpreterOptions? options;

  try {
    options = InterpreterOptions()..threads = numThreads;

    var xnnpackAttached = false;
    if (useXnnpack) {
      XNNPackDelegateOptions? xnnOptions;
      try {
        xnnOptions = XNNPackDelegateOptions(numThreads: numThreads);
        delegate = XNNPackDelegate(options: xnnOptions);
        options.addDelegate(delegate);
        xnnpackAttached = true;
      } catch (_) {
        delegate?.delete();
        delegate = null;
      } finally {
        xnnOptions?.delete();
      }
    }

    interpreter = Interpreter.fromBuffer(
      modelBytes,
      options: options,
    );

    final activeDelegate = xnnpackAttached && interpreter.hasActiveDelegate;
    if (!activeDelegate && delegate != null) {
      // Interpreter internally fell back without the delegate; release it now.
      delegate.delete();
      delegate = null;
    }

    final inputTensors = interpreter.getInputTensors();
    final outputTensors = interpreter.getOutputTensors();
    if (inputTensors.length != 1 || outputTensors.length != 1) {
      await _safeDispose(
        isolateInterpreter: null,
        interpreter: interpreter,
        delegate: delegate,
      );
      throw StateError(
        'Incompatible LiteRT tensor count: expected 1 input and 1 output, '
        'found ${inputTensors.length} inputs and ${outputTensors.length} outputs.',
      );
    }

    final inputTensor = inputTensors.first;
    final outputTensor = outputTensors.first;

    if (useIsolate) {
      isolateInterpreter = await IsolateInterpreter.create(
        address: interpreter.address,
        debugName: 'ChkobbaAiLiteRtIsolate',
      );
    }

    return _NativeLiteRtSession(
      interpreter: interpreter,
      isolateInterpreter: isolateInterpreter,
      delegate: delegate,
      xnnpackActive: activeDelegate,
      inputShape: List<int>.unmodifiable(inputTensor.shape),
      inputType: inputTensor.type,
      outputShape: List<int>.unmodifiable(outputTensor.shape),
      outputType: outputTensor.type,
    );
  } catch (_) {
    await _safeDispose(
      isolateInterpreter: isolateInterpreter,
      interpreter: interpreter,
      delegate: delegate,
    );
    rethrow;
  } finally {
    options?.delete();
  }
}

Future<void> _safeDispose({
  required IsolateInterpreter? isolateInterpreter,
  required Interpreter? interpreter,
  required XNNPackDelegate? delegate,
}) async {
  try {
    await isolateInterpreter?.close();
  } finally {
    try {
      interpreter?.close();
    } finally {
      delegate?.delete();
    }
  }
}

class _NativeLiteRtSession implements LiteRtSession {
  Interpreter? _interpreter;
  IsolateInterpreter? _isolateInterpreter;
  XNNPackDelegate? _delegate;

  @override
  final bool xnnpackActive;

  @override
  bool get isolateActive => _isolateInterpreter != null;

  @override
  final List<int> inputShape;

  @override
  final TensorType inputType;

  @override
  final List<int> outputShape;

  @override
  final TensorType outputType;

  int _lastInferenceDurationMicroseconds = 0;

  @override
  int get lastInferenceDurationMicroseconds =>
      _lastInferenceDurationMicroseconds;

  _NativeLiteRtSession({
    required Interpreter interpreter,
    required IsolateInterpreter? isolateInterpreter,
    required XNNPackDelegate? delegate,
    required this.xnnpackActive,
    required this.inputShape,
    required this.inputType,
    required this.outputShape,
    required this.outputType,
  })  : _interpreter = interpreter,
        _isolateInterpreter = isolateInterpreter,
        _delegate = delegate;

  @override
  Future<void> run(Float32List input, Float32List output) async {
    final interpreter = _interpreter;
    if (interpreter == null) {
      throw StateError('Native LiteRT session is closed.');
    }
    final isolate = _isolateInterpreter;
    if (isolate != null) {
      final sw = Stopwatch()..start();
      await isolate.run(input, output);
      _lastInferenceDurationMicroseconds = sw.elapsedMicroseconds;
      return;
    }

    interpreter.run(input, output);
    _lastInferenceDurationMicroseconds =
        interpreter.lastInferenceDurationMicroseconds;
  }

  @override
  Future<void> close() async {
    final isolate = _isolateInterpreter;
    final interpreter = _interpreter;
    final delegate = _delegate;
    _isolateInterpreter = null;
    _interpreter = null;
    _delegate = null;
    await _safeDispose(
      isolateInterpreter: isolate,
      interpreter: interpreter,
      delegate: delegate,
    );
  }
}
