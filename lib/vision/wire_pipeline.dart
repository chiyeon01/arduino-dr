import 'dart:math' as math;
import 'dart:typed_data';

import 'package:arduino_checker/vision/wire_geometry.dart';
import 'package:arduino_checker/vision/yolo_seg_decoder.dart';
import 'package:image/image.dart' as img;

/// 모델 입력(0~1 RGB, [1, S, S, 3])을 받아 출력 텐서들을 돌려주는 함수.
/// 앱에서는 TFLite 인터프리터, 테스트에서는 가짜 함수가 들어간다.
typedef ModelRunner = List<ModelOutput> Function(Float32List input);

/// 사진 속 좌표. 사진 왼쪽 위가 (0, 0), 오른쪽 아래가 (1, 1).
class NormPoint {
  final double x;
  final double y;

  const NormPoint(this.x, this.y);

  String get label => '(${x.toStringAsFixed(2)}, ${y.toStringAsFixed(2)})';
}

/// 사진 한 장에서 찾은 전선 하나.
class WireInfo {
  /// 오버레이 그림에 붙은 번호. (1부터)
  final int number;
  final String color;
  final double score;
  final NormPoint endA;
  final NormPoint endB;

  /// 각 끝이 어디에 있는지. (예: "아두이노 보드 위쪽 가장자리", "빵판 위")
  final String endAPlace;
  final String endBPlace;

  /// 전선을 따라간 길이 / 사진 긴 변.
  final double lengthRatio;

  const WireInfo({
    required this.number,
    required this.color,
    required this.score,
    required this.endA,
    required this.endB,
    required this.endAPlace,
    required this.endBPlace,
    required this.lengthRatio,
  });
}

/// 사진 한 장을 온디바이스 모델로 살펴본 결과.
class WirePhotoAnalysis {
  /// 찍은 방향. (예: 위에서, 오른쪽 45°)
  final String direction;
  final List<WireInfo> wires;
  final int boardCount;
  final int breadboardCount;
  final int componentCount;
  final int wireEndCount;

  /// 전선만 남기고 나머지를 어둡게 만든 "누끼" 그림 + 끝점 번호. JPEG.
  final Uint8List overlayJpeg;

  /// 전처리부터 그림까지 걸린 시간(ms).
  final int elapsedMs;

  const WirePhotoAnalysis({
    required this.direction,
    required this.wires,
    required this.boardCount,
    required this.breadboardCount,
    required this.componentCount,
    required this.wireEndCount,
    required this.overlayJpeg,
    required this.elapsedMs,
  });

  /// 진단 Agent에게 함께 보낼 설명 글.
  String get summary {
    final out = StringBuffer();
    out.writeln('[$direction] 온디바이스 전선 분할 모델 결과 (${elapsedMs}ms)');
    out.writeln(
      '- 감지: 아두이노 보드 $boardCount개, 빵판 $breadboardCount개, '
      '부품 $componentCount개, 전선 끝(핀) $wireEndCount개, 전선 ${wires.length}개',
    );
    for (final w in wires) {
      out.writeln(
        '- 전선 #${w.number} ${w.color} (확신 ${(w.score * 100).round()}%): '
        '끝A ${w.endA.label} ${w.endAPlace} ↔ 끝B ${w.endB.label} ${w.endBPlace}, '
        '길이 사진의 ${(w.lengthRatio * 100).round()}%',
      );
    }
    if (wires.isEmpty) out.writeln('- 전선을 찾지 못했어요. (가려졌거나 모델이 놓쳤을 수 있음)');
    return out.toString().trimRight();
  }
}

/// 클래스 이름으로 역할을 나눈다. labels.txt의 이름을 바꿔도 아래 규칙에 맞으면 된다.
enum VisionRole { wire, wireEnd, board, breadboard, component }

VisionRole roleOf(String label) {
  final name = label.toLowerCase().trim();
  if (name == 'wire' || name == 'jumper_wire' || name == 'jumper') {
    return VisionRole.wire;
  }
  if (name.contains('end') || name.contains('tip') || name.contains('pin')) {
    return VisionRole.wireEnd;
  }
  if (name.contains('breadboard')) return VisionRole.breadboard;
  if (name.contains('arduino') || name.contains('board')) return VisionRole.board;
  if (name.contains('wire')) return VisionRole.wire;
  return VisionRole.component;
}

/// 사진 한 장을 전처리 → 모델 → 후처리 → 오버레이까지 한 번에 처리한다.
///
/// 순수 Dart라서 백그라운드 isolate에서 돌릴 수 있고, 모델 없이도 테스트할 수 있다.
class WirePipeline {
  final List<String> labels;
  final int inputSize;
  final ModelRunner run;

  /// 오버레이와 색 계산에 쓰는 사진의 긴 변. (Claude에 보낼 크기)
  final int workSize;

  WirePipeline({
    required this.labels,
    required this.run,
    this.inputSize = 640,
    this.workSize = 1024,
  });

  WirePhotoAnalysis? analyze(Uint8List photoBytes, String direction) {
    final watch = Stopwatch()..start();
    final decoded = img.decodeImage(photoBytes);
    if (decoded == null) return null;

    var photo = img.bakeOrientation(decoded);
    final longSide = math.max(photo.width, photo.height);
    if (longSide > workSize) {
      photo = photo.width >= photo.height
          ? img.copyResize(photo, width: workSize)
          : img.copyResize(photo, height: workSize);
    }
    final w = photo.width;
    final h = photo.height;
    final rgb = photo.getBytes(order: img.ChannelOrder.rgb);

    // letterbox: 비율을 지키며 S×S 안에 넣고 남는 곳은 회색(114)으로 채운다. (Ultralytics와 같게)
    final ratio = inputSize / math.max(w, h);
    final nw = (w * ratio).round();
    final nh = (h * ratio).round();
    final padX = (inputSize - nw) / 2;
    final padY = (inputSize - nh) / 2;
    final resized = img.copyResize(
      photo,
      width: nw,
      height: nh,
      interpolation: img.Interpolation.linear,
    );
    final resizedRgb = resized.getBytes(order: img.ChannelOrder.rgb);
    final input = Float32List(inputSize * inputSize * 3)
      ..fillRange(0, inputSize * inputSize * 3, 114 / 255);
    final ox = padX.floor();
    final oy = padY.floor();
    for (var y = 0; y < nh; y++) {
      for (var x = 0; x < nw; x++) {
        final src = (y * nw + x) * 3;
        final dst = ((y + oy) * inputSize + (x + ox)) * 3;
        input[dst] = resizedRgb[src] / 255;
        input[dst + 1] = resizedRgb[src + 1] / 255;
        input[dst + 2] = resizedRgb[src + 2] / 255;
      }
    }

    final outputs = run(input);
    ModelOutput? preds;
    ModelOutput? protos;
    for (final o in outputs) {
      if (o.shape.length == 3) preds ??= o;
      if (o.shape.length == 4) protos ??= o;
    }
    if (preds == null) return null;

    final detections = YoloSegDecoder(
      numClasses: labels.length,
      inputSize: inputSize,
    ).decode(preds, protos);

    // 모델 입력 좌표 → 사진 좌표
    double toPhotoX(double x) => ((x - ox) / ratio).clamp(0, w - 1).toDouble();
    double toPhotoY(double y) => ((y - oy) / ratio).clamp(0, h - 1).toDouble();

    final boards = <Detection>[];
    final breadboards = <Detection>[];
    final ends = <Detection>[];
    final wires = <Detection>[];
    var components = 0;
    for (final d in detections) {
      final label = d.classId < labels.length ? labels[d.classId] : '';
      switch (roleOf(label)) {
        case VisionRole.wire:
          wires.add(d);
        case VisionRole.wireEnd:
          ends.add(d);
        case VisionRole.board:
          boards.add(d);
        case VisionRole.breadboard:
          breadboards.add(d);
        case VisionRole.component:
          components++;
      }
    }

    // 전선 마스크를 사진 크기로 합친다. (값 = 전선 번호, 0은 배경)
    final wireMap = Uint8List(w * h);
    final infos = <WireInfo>[];
    final endPoints = <(int, double, double, Color8)>[];
    wires.sort((a, b) => a.x1.compareTo(b.x1));
    for (final det in wires) {
      final mask = det.mask;
      if (mask == null) continue;
      final mw = det.maskWidth;
      final mh = det.maskHeight;
      final wireEnds = findWireEnds(mask, mw, mh);
      if (wireEnds == null || wireEnds.pixelCount < 4) continue;
      final number = infos.length + 1;
      if (number > 250) break;

      // 사진 픽셀마다 마스크를 보고 칠하면서 전선 색도 모은다.
      final rs = <int>[], gs = <int>[], bs = <int>[];
      final sx = mw / inputSize;
      final sy = mh / inputSize;
      final px1 = toPhotoX(det.x1).floor();
      final px2 = toPhotoX(det.x2).ceil();
      final py1 = toPhotoY(det.y1).floor();
      final py2 = toPhotoY(det.y2).ceil();
      for (var y = py1; y <= py2 && y < h; y++) {
        final my = ((y * ratio + oy) * sy).floor();
        if (my < 0 || my >= mh) continue;
        for (var x = px1; x <= px2 && x < w; x++) {
          final mx = ((x * ratio + ox) * sx).floor();
          if (mx < 0 || mx >= mw) continue;
          if (mask[my * mw + mx] == 0) continue;
          final i = y * w + x;
          if (wireMap[i] == 0) wireMap[i] = number;
          rs.add(rgb[i * 3]);
          gs.add(rgb[i * 3 + 1]);
          bs.add(rgb[i * 3 + 2]);
        }
      }
      final color = rs.isEmpty
          ? '알 수 없음'
          : wireColorName(_median(rs), _median(gs), _median(bs));

      double gx(GridPoint p) => toPhotoX((p.x + 0.5) / sx);
      double gy(GridPoint p) => toPhotoY((p.y + 0.5) / sy);
      final ax = gx(wireEnds.a), ay = gy(wireEnds.a);
      final bx = gx(wireEnds.b), by = gy(wireEnds.b);

      String place(double x, double y) {
        // 모델 좌표로 되돌려서 다른 물체 박스와 비교한다.
        final mx = x * ratio + ox;
        final my = y * ratio + oy;
        final parts = <String>[];
        final nearEnd = ends.any((e) => e.contains(mx, my, margin: 6));
        for (final b in boards) {
          if (b.contains(mx, my, margin: 8)) {
            parts.add('아두이노 보드 ${_edgeName(b, mx, my)}');
            break;
          }
        }
        if (parts.isEmpty) {
          for (final b in breadboards) {
            if (b.contains(mx, my, margin: 4)) {
              parts.add('빵판 ${_edgeName(b, mx, my)}');
              break;
            }
          }
        }
        if (parts.isEmpty) parts.add('보드·빵판 밖');
        if (nearEnd) parts.add('(꽂힌 끝 감지)');
        return parts.join(' ');
      }

      final pathPixels = wireEnds.pathLength / sx / ratio;
      infos.add(WireInfo(
        number: number,
        color: color,
        score: det.score,
        endA: NormPoint(ax / w, ay / h),
        endB: NormPoint(bx / w, by / h),
        endAPlace: place(ax, ay),
        endBPlace: place(bx, by),
        lengthRatio: pathPixels / math.max(w, h),
      ));
      final c = _palette[(number - 1) % _palette.length];
      endPoints.add((number, ax, ay, c));
      endPoints.add((number, bx, by, c));
    }

    final overlay = _drawOverlay(
      rgb, w, h, wireMap, endPoints,
      [
        for (final b in [...boards, ...breadboards])
          (toPhotoX(b.x1), toPhotoY(b.y1), toPhotoX(b.x2), toPhotoY(b.y2)),
      ],
    );

    watch.stop();
    return WirePhotoAnalysis(
      direction: direction,
      wires: infos,
      boardCount: boards.length,
      breadboardCount: breadboards.length,
      componentCount: components,
      wireEndCount: ends.length,
      overlayJpeg: overlay,
      elapsedMs: watch.elapsedMilliseconds,
    );
  }
}

typedef Color8 = (int, int, int);

const _palette = <Color8>[
  (255, 64, 129),
  (0, 229, 255),
  (255, 234, 0),
  (118, 255, 3),
  (213, 0, 249),
  (255, 145, 0),
  (41, 121, 255),
  (255, 255, 255),
];

int _median(List<int> values) {
  values.sort();
  return values[values.length ~/ 2];
}

/// 박스 안에서 점이 어느 쪽에 있는지. (핀 헤더가 보드 가장자리에 있어서 도움이 된다)
String _edgeName(Detection box, double x, double y) {
  final fx = (x - box.x1) / math.max(1, box.width);
  final fy = (y - box.y1) / math.max(1, box.height);
  final v = fy < 0.25 ? '위쪽' : (fy > 0.75 ? '아래쪽' : '가운데');
  final hz = fx < 0.25 ? '왼쪽' : (fx > 0.75 ? '오른쪽' : '');
  final where = [v, hz].where((s) => s.isNotEmpty).join(' ');
  return '$where (박스 안 ${(fx * 100).round()}%, ${(fy * 100).round()}%)';
}

/// 전선만 원래 색으로 남기고 나머지는 어둡고 흐리게 만든 뒤, 끝점에 번호를 단다.
Uint8List _drawOverlay(
  Uint8List rgb,
  int w,
  int h,
  Uint8List wireMap,
  List<(int, double, double, Color8)> endPoints,
  List<(double, double, double, double)> boxes,
) {
  final out = Uint8List(w * h * 3);
  for (var i = 0; i < w * h; i++) {
    final r = rgb[i * 3], g = rgb[i * 3 + 1], b = rgb[i * 3 + 2];
    if (wireMap[i] != 0) {
      out[i * 3] = r;
      out[i * 3 + 1] = g;
      out[i * 3 + 2] = b;
    } else {
      final gray = ((r * 299 + g * 587 + b * 114) ~/ 1000) * 0.22;
      out[i * 3] = gray.round();
      out[i * 3 + 1] = gray.round();
      out[i * 3 + 2] = gray.round();
    }
  }
  final image = img.Image.fromBytes(
    width: w,
    height: h,
    bytes: out.buffer,
    numChannels: 3,
    order: img.ChannelOrder.rgb,
  );

  // 전선 테두리를 전선 번호 색으로 그려서 겹친 전선도 구분되게 한다.
  for (var y = 1; y < h - 1; y++) {
    for (var x = 1; x < w - 1; x++) {
      final n = wireMap[y * w + x];
      if (n == 0) continue;
      final edge = wireMap[y * w + x - 1] != n ||
          wireMap[y * w + x + 1] != n ||
          wireMap[(y - 1) * w + x] != n ||
          wireMap[(y + 1) * w + x] != n;
      if (!edge) continue;
      final c = _palette[(n - 1) % _palette.length];
      image.setPixelRgb(x, y, c.$1, c.$2, c.$3);
    }
  }

  for (final (x1, y1, x2, y2) in boxes) {
    img.drawRect(
      image,
      x1: x1.round(),
      y1: y1.round(),
      x2: x2.round(),
      y2: y2.round(),
      color: img.ColorRgb8(120, 120, 120),
      thickness: 2,
    );
  }

  final radius = math.max(6, (math.max(w, h) / 90).round());
  for (final (n, x, y, c) in endPoints) {
    final cx = x.round(), cy = y.round();
    img.fillCircle(image, x: cx, y: cy, radius: radius + 2, color: img.ColorRgb8(0, 0, 0));
    img.fillCircle(image, x: cx, y: cy, radius: radius, color: img.ColorRgb8(c.$1, c.$2, c.$3));
    img.drawString(
      image,
      '$n',
      font: img.arial24,
      x: cx + radius + 3,
      y: cy - 12,
      color: img.ColorRgb8(255, 255, 255),
    );
  }

  return Uint8List.fromList(img.encodeJpg(image, quality: 85));
}
