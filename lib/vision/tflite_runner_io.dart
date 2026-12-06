import 'dart:isolate';
import 'dart:typed_data';

import 'package:arduino_checker/vision/wire_pipeline.dart';
import 'package:arduino_checker/vision/yolo_seg_decoder.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

/// 안드로이드·iOS 등에서 TFLite 모델로 사진들을 살펴본다.
///
/// 사진 디코딩, 추론, 마스크 후처리, 오버레이 그리기를 모두 백그라운드 isolate에서 해서
/// 화면이 멈추지 않는다. 인터프리터는 한 번만 만들어 사진 5장에 같이 쓴다.
Future<List<WirePhotoAnalysis>?> runWireModel(
  Uint8List modelBytes,
  List<String> labels,
  List<(Uint8List, String)> photos,
) {
  return Isolate.run(() {
    final options = InterpreterOptions()..threads = 4;
    final interpreter = Interpreter.fromBuffer(modelBytes, options: options);
    try {
      interpreter.allocateTensors();
      final inputTensor = interpreter.getInputTensor(0);
      // [1, S, S, 3]
      final inputSize = inputTensor.shape[1];

      List<ModelOutput> run(Float32List input) {
        interpreter.runInference([_toInputBytes(input, inputTensor)]);
        return [
          for (final t in interpreter.getOutputTensors()) _readOutput(t),
        ];
      }

      final pipeline = WirePipeline(
        labels: labels,
        run: run,
        inputSize: inputSize,
      );
      return [
        for (final (bytes, direction) in photos)
          ?pipeline.analyze(bytes, direction),
      ];
    } finally {
      interpreter.close();
    }
  });
}

/// float32 모델이면 그대로, int8/uint8로 양자화된 모델이면 양자화해서 넣는다.
Uint8List _toInputBytes(Float32List input, Tensor tensor) {
  switch (tensor.type) {
    case TensorType.float32:
      return input.buffer.asUint8List();
    case TensorType.int8:
      final q = tensor.params;
      final out = Int8List(input.length);
      for (var i = 0; i < input.length; i++) {
        out[i] = (input[i] / q.scale + q.zeroPoint).round().clamp(-128, 127);
      }
      return out.buffer.asUint8List();
    case TensorType.uint8:
      final q = tensor.params;
      final out = Uint8List(input.length);
      for (var i = 0; i < input.length; i++) {
        out[i] = (input[i] / q.scale + q.zeroPoint).round().clamp(0, 255);
      }
      return out;
    default:
      throw UnsupportedError('지원하지 않는 입력 형식: ${tensor.type}');
  }
}

ModelOutput _readOutput(Tensor tensor) {
  // 네이티브 메모리를 가리키는 view라서 복사해 둔다.
  final bytes = Uint8List.fromList(tensor.data);
  final shape = tensor.shape;
  switch (tensor.type) {
    case TensorType.float32:
      return ModelOutput(bytes.buffer.asFloat32List(), shape);
    case TensorType.int8:
      final q = tensor.params;
      final raw = bytes.buffer.asInt8List();
      return ModelOutput(
        Float32List.fromList([for (final v in raw) (v - q.zeroPoint) * q.scale]),
        shape,
      );
    case TensorType.uint8:
      final q = tensor.params;
      return ModelOutput(
        Float32List.fromList([for (final v in bytes) (v - q.zeroPoint) * q.scale]),
        shape,
      );
    default:
      throw UnsupportedError('지원하지 않는 출력 형식: ${tensor.type}');
  }
}
