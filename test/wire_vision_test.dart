import 'dart:math' as math;
import 'dart:typed_data';

import 'package:arduino_checker/models/arduino_file.dart';
import 'package:arduino_checker/models/diagnosis_result.dart';
import 'package:arduino_checker/models/picked_photo.dart';
import 'package:arduino_checker/prompts/wiring_diagnosis_prompt.dart';
import 'package:arduino_checker/screens/diagnosis_screen.dart';
import 'package:arduino_checker/vision/wire_geometry.dart';
import 'package:arduino_checker/vision/wire_pipeline.dart';
import 'package:arduino_checker/vision/wire_vision.dart';
import 'package:arduino_checker/vision/yolo_seg_decoder.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

const labels = ['wire', 'wire_end', 'arduino', 'breadboard', 'component'];

/// YOLO11-seg TFLite와 같은 모양의 가짜 출력을 만든다.
/// [boxes]: (클래스, 점수, cx, cy, w, h) — 0~1 정규화 좌표.
/// [maskOn]: 프로토 마스크(160×160)에서 0번 채널을 켤 칸.
(ModelOutput, ModelOutput) fakeOutputs(
  List<(int, double, double, double, double, double)> boxes,
  bool Function(int x, int y) maskOn, {
  int anchors = 50,
}) {
  const nc = 5, nm = 32, mp = 160;
  final channels = 4 + nc + nm;
  final preds = Float32List(channels * anchors);
  for (var i = 0; i < boxes.length; i++) {
    final (cls, score, cx, cy, w, h) = boxes[i];
    preds[0 * anchors + i] = cx;
    preds[1 * anchors + i] = cy;
    preds[2 * anchors + i] = w;
    preds[3 * anchors + i] = h;
    preds[(4 + cls) * anchors + i] = score;
    preds[(4 + nc) * anchors + i] = 1; // 마스크 계수 0번만 1
  }
  final protos = Float32List(mp * mp * nm);
  for (var y = 0; y < mp; y++) {
    for (var x = 0; x < mp; x++) {
      protos[(y * mp + x) * nm] = maskOn(x, y) ? 4 : -4;
    }
  }
  return (
    ModelOutput(preds, [1, channels, anchors]),
    ModelOutput(protos, [1, mp, mp, nm]),
  );
}

void main() {
  test('YOLO-seg 출력: 정규화 좌표를 픽셀로 바꾸고, 겹친 박스는 하나만 남기고, 마스크를 박스 안에만 만든다', () {
    final (preds, protos) = fakeOutputs(
      [
        (0, 0.9, 0.5, 0.5, 0.5, 0.25),
        (0, 0.6, 0.51, 0.5, 0.5, 0.25), // 같은 전선을 또 찾음 → NMS로 지움
        (2, 0.8, 0.2, 0.2, 0.2, 0.2),
        (1, 0.1, 0.8, 0.8, 0.1, 0.1), // 점수가 낮아서 버림
      ],
      (x, y) => true,
    );
    final dets = const YoloSegDecoder(numClasses: 5).decode(preds, protos);

    expect(dets.length, 2);
    final wire = dets.firstWhere((d) => d.classId == 0);
    expect(wire.score, closeTo(0.9, 1e-6));
    expect(wire.x1, closeTo(160, 1e-3));
    expect(wire.x2, closeTo(480, 1e-3));
    expect(wire.y1, closeTo(240, 1e-3));

    // 마스크는 박스(160×160 격자에서 x 40~120, y 60~100) 안에서만 켜진다.
    final mask = wire.mask!;
    expect(wire.maskWidth, 160);
    expect(mask[80 * 160 + 80], 1);
    expect(mask[10 * 160 + 10], 0);
    expect(mask[80 * 160 + 130], 0);
  });

  test('클래스 수가 출력과 다르면 알기 쉬운 오류를 낸다', () {
    final (preds, protos) = fakeOutputs([], (x, y) => false);
    expect(
      () => const YoloSegDecoder(numClasses: 3).decode(preds, protos),
      throwsArgumentError,
    );
  });

  test('휘어진 전선 마스크에서도 양 끝점과 따라간 길이를 찾는다', () {
    // ㄱ자 전선: (2,2)→(30,2) 가로, (30,2)→(30,25) 세로, 그리고 떨어진 잡음 한 점.
    const w = 40, h = 30;
    final mask = Uint8List(w * h);
    for (var x = 2; x <= 30; x++) {
      mask[2 * w + x] = 1;
      mask[3 * w + x] = 1;
    }
    for (var y = 2; y <= 25; y++) {
      mask[y * w + 30] = 1;
      mask[y * w + 31] = 1;
    }
    mask[28 * w + 5] = 1;

    final ends = findWireEnds(mask, w, h)!;
    final pts = {ends.a, ends.b};
    bool near(GridPoint p, int x, int y) =>
        (p.x - x).abs() <= 1 && (p.y - y).abs() <= 1;
    expect(pts.any((p) => near(p, 2, 2) || near(p, 2, 3)), isTrue);
    expect(pts.any((p) => near(p, 30, 25) || near(p, 31, 25)), isTrue);
    // 직선 거리(약 36)보다 전선을 따라간 거리(약 51)가 길다.
    expect(ends.pathLength, greaterThan(48));
    expect(findWireEnds(Uint8List(w * h), w, h), isNull);
  });

  test('전선 색 이름', () {
    expect(wireColorName(220, 30, 30), '빨강');
    expect(wireColorName(20, 20, 20), '검정');
    expect(wireColorName(240, 240, 240), '흰색');
    expect(wireColorName(240, 220, 40), '노랑');
    expect(wireColorName(30, 160, 60), '초록');
    expect(wireColorName(30, 80, 220), '파랑');
    expect(wireColorName(240, 130, 20), '주황');
  });

  test('사진 한 장: letterbox → 모델 → 전선 누끼·끝점·색 → 오버레이 JPEG', () {
    // 320×240 사진에 빨간 대각선 전선 (40,60) → (280,180)
    final photo = img.Image(width: 320, height: 240);
    img.fill(photo, color: img.ColorRgb8(235, 235, 225));
    img.drawLine(photo,
        x1: 40, y1: 60, x2: 280, y2: 180, color: img.ColorRgb8(210, 30, 30), thickness: 9);
    // 아두이노 보드 자리
    img.fillRect(photo, x1: 10, y1: 30, x2: 90, y2: 100, color: img.ColorRgb8(0, 120, 140));
    final bytes = Uint8List.fromList(img.encodePng(photo));

    // 640 입력: 비율 2, 위아래로 80씩 여백. 사진 좌표 → 정규화 입력 좌표
    double nx(double x) => x * 2 / 640;
    double ny(double y) => (y * 2 + 80) / 640;
    final (preds, protos) = fakeOutputs(
      [
        (0, 0.88, nx(160), ny(120), nx(250) - nx(0), (240 - 60) * 2 / 640 * 0.85),
        (2, 0.8, nx(50), ny(65), nx(80) - nx(0), 70 * 2 / 640),
      ],
      (x, y) {
        // 프로토 격자(160) → 입력(640) → 사진 좌표에서 선까지 거리
        final px = (x + 0.5) * 4 / 2;
        final py = ((y + 0.5) * 4 - 80) / 2;
        if (px < 40 || px > 280) return false;
        final lineY = 60 + (px - 40) * 0.5;
        return (py - lineY).abs() < 4;
      },
    );

    var calls = 0;
    final pipeline = WirePipeline(
      labels: labels,
      run: (input) {
        calls++;
        expect(input.length, 640 * 640 * 3);
        // 여백은 회색(114), 사진 자리는 사진 색
        expect(input[0], closeTo(114 / 255, 1e-6));
        return [preds, protos];
      },
    );
    final result = pipeline.analyze(bytes, '위에서')!;

    expect(calls, 1);
    expect(result.wires.length, 1);
    expect(result.boardCount, 1);
    final wire = result.wires.first;
    expect(wire.color, '빨강');
    final xs = [wire.endA.x, wire.endB.x]..sort();
    expect(xs.first, closeTo(40 / 320, 0.04));
    expect(xs.last, closeTo(280 / 320, 0.04));
    final left = wire.endA.x < wire.endB.x ? wire.endAPlace : wire.endBPlace;
    expect(left, contains('아두이노 보드'));
    expect(wire.lengthRatio, closeTo(math.sqrt(240 * 240 + 120 * 120) / 320, 0.08));

    expect(result.summary, contains('[위에서]'));
    expect(result.summary, contains('전선 #1 빨강'));
    final overlay = img.decodeJpg(result.overlayJpeg)!;
    expect(overlay.width, 320);
    // 전선 밖은 어둡게, 전선 위는 원래 색에 가깝게
    expect(overlay.getPixel(300, 20).r, lessThan(70));
    expect(overlay.getPixel(160, 120).r, greaterThan(150));
  });

  test('전선 분석 결과는 같은 방향 사진 바로 뒤에 글과 누끼 그림으로 붙는다', () {
    final message = buildWiringDiagnosisMessage(
      'Uno',
      [ArduinoFile(name: 'sketch.ino', content: 'void setup() {}')],
      [
        DiagnosisPhotoInput(base64Image: 'A', mediaType: 'image/jpeg', direction: '위에서'),
        DiagnosisPhotoInput(base64Image: 'B', mediaType: 'image/jpeg', direction: '오른쪽 45°'),
      ],
      vision: [
        WireVisionInput(direction: '오른쪽 45°', summary: '[오른쪽 45°] 전선 3개', overlayBase64: 'C'),
      ],
    );
    final texts = [for (final b in message) b['type'] == 'text' ? b['text'] : b['source']['data']];
    final i = texts.indexOf('B');
    expect(texts[i + 1], '[오른쪽 45°] 전선 3개');
    expect(texts[i + 3], 'C');
    expect(message.where((b) => b['type'] == 'image').length, 3);
    expect(wiringDiagnosisPrompt.system, contains('온디바이스 전선 분할 모델'));
  });

  test('모델 파일이 없으면 빈 결과를 돌려주고 진단은 사진만으로 계속된다', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    WireVision.reset();
    WireVision.bundle = _EmptyBundle();
    expect(await WireVision.isAvailable(), isFalse);
    final result = await WireVision.analyzeAll([
      PickedPhoto(bytes: Uint8List(10), mediaType: 'image/jpeg', side: '위에서'),
    ]);
    expect(result, isEmpty);
    WireVision.reset();
  });

  test('labels.txt는 빈 줄과 주석을 건너뛴다', () {
    expect(parseLabels('# 주석\nwire\n\nwire_end\r\narduino\n'), ['wire', 'wire_end', 'arduino']);
    expect(roleOf('wire'), VisionRole.wire);
    expect(roleOf('wire_end'), VisionRole.wireEnd);
    expect(roleOf('arduino'), VisionRole.board);
    expect(roleOf('breadboard'), VisionRole.breadboard);
    expect(roleOf('led'), VisionRole.component);
  });

  testWidgets('진단 결과 화면은 전선 누끼 그림을 보여준다', (tester) async {
    final png = Uint8List.fromList(img.encodePng(img.Image(width: 4, height: 4)));
    await tester.pumpWidget(MaterialApp(
      home: DiagnosisScreen(
        board: 'Uno',
        files: [ArduinoFile(name: 'a.ino', content: '')],
        photos: [PickedPhoto(bytes: png, mediaType: 'image/png', side: '위에서')],
        diagnose: (board, files, photos) async => DiagnosisResult(
          summary: 'LED 선이 빠졌어요',
          wireOverlays: [WireOverlay(direction: '위에서', imageBytes: png, wireCount: 4)],
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.scrollUntilVisible(find.text('위에서 · 전선 4개'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('온디바이스 AI가 찾은 전선'), findsOneWidget);
    expect(find.text('위에서 · 전선 4개'), findsOneWidget);
  });
}

class _EmptyBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      throw FlutterError('없는 에셋: $key');
}
