import 'package:arduino_checker/models/picked_photo.dart';
import 'package:arduino_checker/vision/wire_pipeline.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'tflite_runner_stub.dart'
    if (dart.library.ffi) 'tflite_runner_io.dart' as runner;

/// 온디바이스 전선 분할 모델(YOLO11n-seg TFLite)로 사진 속 전선을 찾는다.
///
/// assets/models/wire_seg.tflite 가 없거나, 웹이거나, 모델이 실패하면
/// 빈 목록을 돌려준다. 그러면 진단은 지금처럼 사진만 보내서 그대로 동작한다.
class WireVision {
  static const modelAsset = 'assets/models/wire_seg.tflite';
  static const labelsAsset = 'assets/models/labels.txt';

  /// 테스트에서 에셋 대신 끼워 넣을 수 있다.
  static AssetBundle? bundle;

  static Uint8List? _modelBytes;
  static List<String>? _labels;
  static bool _missing = false;

  /// 모델 파일이 있으면 true. (처음 부를 때 한 번만 읽는다)
  static Future<bool> isAvailable() async => await _load();

  static Future<bool> _load() async {
    if (_modelBytes != null) return true;
    if (_missing) return false;
    final assets = bundle ?? rootBundle;
    try {
      final data = await assets.load(modelAsset);
      final labelText = await assets.loadString(labelsAsset);
      final labels = parseLabels(labelText);
      if (data.lengthInBytes < 1024 || labels.isEmpty) {
        throw StateError('모델 또는 라벨 파일이 비어 있어요.');
      }
      _modelBytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      _labels = labels;
      return true;
    } catch (e) {
      debugPrint('전선 모델 없음 → 사진만으로 진단합니다. ($e)');
      _missing = true;
      return false;
    }
  }

  /// 사진들을 살펴본다. 실패해도 예외를 던지지 않고 빈 목록을 돌려준다.
  static Future<List<WirePhotoAnalysis>> analyzeAll(
    List<PickedPhoto> photos,
  ) async {
    if (photos.isEmpty || !await _load()) return [];
    try {
      final result = await runner.runWireModel(_modelBytes!, _labels!, [
        for (final p in photos) (p.bytes, p.side),
      ]);
      return result ?? [];
    } catch (e) {
      debugPrint('전선 모델 실행 실패 → 사진만으로 진단합니다. ($e)');
      return [];
    }
  }

  /// 테스트용: 읽어 둔 모델을 비운다.
  @visibleForTesting
  static void reset() {
    _modelBytes = null;
    _labels = null;
    _missing = false;
    bundle = null;
  }
}

/// labels.txt: 한 줄에 클래스 이름 하나. 순서가 학습할 때의 클래스 번호와 같아야 한다.
/// 빈 줄과 #으로 시작하는 줄은 건너뛴다.
List<String> parseLabels(String text) => [
      for (final line in text.split('\n'))
        if (line.trim().isNotEmpty && !line.trim().startsWith('#')) line.trim(),
    ];
