import 'dart:math' as math;
import 'dart:typed_data';

/// 모델 출력 텐서 하나. (모양과 값)
class ModelOutput {
  final Float32List data;
  final List<int> shape;

  const ModelOutput(this.data, this.shape);
}

/// 모델이 찾은 물체 하나.
///
/// 좌표는 모델 입력 이미지(예: 640×640, letterbox된 상태) 기준 픽셀이다.
class Detection {
  final int classId;
  final double score;
  final double x1, y1, x2, y2;

  /// 분할 마스크. [maskWidth]×[maskHeight] 크기(보통 160×160)로,
  /// 모델 입력 이미지 전체를 덮는다. 1이면 물체, 0이면 배경.
  /// 분할 모델이 아니면 null.
  Uint8List? mask;
  int maskWidth = 0;
  int maskHeight = 0;

  /// 마스크 계수. (프로토타입 마스크와 곱해서 마스크를 만든다)
  final Float32List? coeffs;

  Detection({
    required this.classId,
    required this.score,
    required this.x1,
    required this.y1,
    required this.x2,
    required this.y2,
    this.coeffs,
  });

  double get width => x2 - x1;
  double get height => y2 - y1;
  double get area => math.max(0, width) * math.max(0, height);

  bool contains(double x, double y, {double margin = 0}) =>
      x >= x1 - margin && x <= x2 + margin && y >= y1 - margin && y <= y2 + margin;
}

/// YOLOv8 / YOLO11 분할(-seg) 모델의 TFLite 출력을 사람이 쓸 수 있는 결과로 바꾼다.
///
/// Ultralytics로 `format=tflite` 내보낸 모델은 출력이 두 개다.
/// - 예측: [1, 4 + 클래스 수 + 32, 8400]  (cx, cy, w, h, 클래스 점수들, 마스크 계수 32개)
/// - 프로토타입 마스크: [1, 160, 160, 32]
///
/// 각 물체의 마스크 = sigmoid(계수 · 프로토타입). 박스 바깥은 지운다.
/// 분할이 아닌 detect 모델(마스크 계수 없음)도 그대로 읽는다.
class YoloSegDecoder {
  final int numClasses;
  final int inputSize;
  final double scoreThreshold;
  final double iouThreshold;
  final int maxDetections;

  const YoloSegDecoder({
    required this.numClasses,
    this.inputSize = 640,
    this.scoreThreshold = 0.35,
    this.iouThreshold = 0.5,
    this.maxDetections = 80,
  });

  List<Detection> decode(ModelOutput preds, [ModelOutput? protos]) {
    if (preds.shape.length != 3) {
      throw ArgumentError('예측 출력 모양이 이상해요: ${preds.shape}');
    }
    final maskDim = protos == null ? 0 : _protoChannels(protos.shape);
    final channels = 4 + numClasses + maskDim;

    // [1, C, N] 이면 채널이 먼저, [1, N, C] 이면 박스가 먼저.
    final bool channelFirst;
    final int count;
    if (preds.shape[1] == channels) {
      channelFirst = true;
      count = preds.shape[2];
    } else if (preds.shape[2] == channels) {
      channelFirst = false;
      count = preds.shape[1];
    } else {
      throw ArgumentError(
        '예측 출력 ${preds.shape}이 클래스 $numClasses개 + 마스크 $maskDim개와 맞지 않아요. '
        'labels.txt의 클래스 수를 확인해주세요.',
      );
    }

    final data = preds.data;
    double at(int c, int i) =>
        channelFirst ? data[c * count + i] : data[i * channels + c];

    // TFLite로 내보낸 모델은 박스를 0~1로 정규화해서 내보낸다. 픽셀이면 그대로 쓴다.
    var maxCoord = 0.0;
    for (var i = 0; i < count; i++) {
      maxCoord = math.max(maxCoord, at(0, i));
    }
    final scale = maxCoord <= 2.0 ? inputSize.toDouble() : 1.0;

    final candidates = <Detection>[];
    for (var i = 0; i < count; i++) {
      var best = -1.0;
      var bestClass = 0;
      for (var c = 0; c < numClasses; c++) {
        final s = at(4 + c, i);
        if (s > best) {
          best = s;
          bestClass = c;
        }
      }
      if (best < scoreThreshold) continue;

      final cx = at(0, i) * scale;
      final cy = at(1, i) * scale;
      final w = at(2, i) * scale;
      final h = at(3, i) * scale;
      Float32List? coeffs;
      if (maskDim > 0) {
        coeffs = Float32List(maskDim);
        for (var k = 0; k < maskDim; k++) {
          coeffs[k] = at(4 + numClasses + k, i);
        }
      }
      candidates.add(Detection(
        classId: bestClass,
        score: best,
        x1: cx - w / 2,
        y1: cy - h / 2,
        x2: cx + w / 2,
        y2: cy + h / 2,
        coeffs: coeffs,
      ));
    }

    final kept = nonMaxSuppression(candidates, iouThreshold, maxDetections);
    if (protos != null && maskDim > 0) {
      for (final det in kept) {
        _buildMask(det, protos, maskDim);
      }
    }
    return kept;
  }

  int _protoChannels(List<int> shape) {
    if (shape.length != 4) {
      throw ArgumentError('마스크 출력 모양이 이상해요: $shape');
    }
    // TFLite는 [1, H, W, 32], ONNX/PyTorch는 [1, 32, H, W].
    return shape[3] < shape[1] ? shape[3] : shape[1];
  }

  void _buildMask(Detection det, ModelOutput protos, int maskDim) {
    final shape = protos.shape;
    final channelLast = shape[3] == maskDim;
    final mh = channelLast ? shape[1] : shape[2];
    final mw = channelLast ? shape[2] : shape[3];
    final p = protos.data;
    final coeffs = det.coeffs!;

    final sx = mw / inputSize;
    final sy = mh / inputSize;
    final bx1 = (det.x1 * sx).floor().clamp(0, mw);
    final by1 = (det.y1 * sy).floor().clamp(0, mh);
    final bx2 = (det.x2 * sx).ceil().clamp(0, mw);
    final by2 = (det.y2 * sy).ceil().clamp(0, mh);

    final mask = Uint8List(mw * mh);
    for (var y = by1; y < by2; y++) {
      for (var x = bx1; x < bx2; x++) {
        var sum = 0.0;
        if (channelLast) {
          final base = (y * mw + x) * maskDim;
          for (var k = 0; k < maskDim; k++) {
            sum += coeffs[k] * p[base + k];
          }
        } else {
          final plane = mw * mh;
          final idx = y * mw + x;
          for (var k = 0; k < maskDim; k++) {
            sum += coeffs[k] * p[k * plane + idx];
          }
        }
        // sigmoid(sum) > 0.5 와 같다.
        if (sum > 0) mask[y * mw + x] = 1;
      }
    }
    det
      ..mask = mask
      ..maskWidth = mw
      ..maskHeight = mh;
  }
}

/// 두 박스가 겹치는 정도. (교집합 / 합집합)
double iou(Detection a, Detection b) {
  final ix = math.max(0.0, math.min(a.x2, b.x2) - math.max(a.x1, b.x1));
  final iy = math.max(0.0, math.min(a.y2, b.y2) - math.max(a.y1, b.y1));
  final inter = ix * iy;
  final union = a.area + b.area - inter;
  return union <= 0 ? 0 : inter / union;
}

/// 같은 클래스끼리 많이 겹치는 박스는 점수가 높은 것 하나만 남긴다.
List<Detection> nonMaxSuppression(
  List<Detection> detections,
  double iouThreshold,
  int maxDetections,
) {
  final sorted = [...detections]..sort((a, b) => b.score.compareTo(a.score));
  final kept = <Detection>[];
  for (final det in sorted) {
    if (kept.length >= maxDetections) break;
    final overlaps = kept.any(
      (k) => k.classId == det.classId && iou(k, det) > iouThreshold,
    );
    if (!overlaps) kept.add(det);
  }
  return kept;
}
