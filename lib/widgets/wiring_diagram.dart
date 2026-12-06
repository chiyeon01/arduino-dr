import 'package:arduino_checker/constants/fonts.dart';
import 'dart:math' as math;

import 'package:arduino_checker/models/arduino_sensor.dart';
import 'package:arduino_checker/widgets/app_title.dart';
import 'package:flutter/material.dart';

/// 예제 코드의 배선을 그림으로 보여주는 구조도.
///
/// 항상 같은 모양: 왼쪽에 Arduino Uno, 오른쪽에 브레드보드(빵판), 센서는 빵판 위쪽에 꽂혀 있다.
/// - 5V·3.3V는 빵판 아래 + 전원줄, GND는 - 전원줄로 간 뒤 점퍼선으로 센서 줄에 이어진다.
/// - 신호선은 보드 핀에서 센서 핀이 꽂힌 줄(e행)로 바로 간다.
/// - 저항 같은 부품이 있는 선은 빵판 가운데 홈을 건너 꽂힌 부품을 지나 센서로 간다.
/// - 전선은 알아보기 쉽게 가로·세로 직선으로만 꺾어 그린다.
/// 그림은 고정된 크기(640x380)로 그린 뒤 화면 너비에 맞춰 늘이거나 줄인다.
/// 누르면 전체 화면으로 열려 두 손가락으로 확대해서 볼 수 있다.
class WiringDiagram extends StatelessWidget {
  final String board;
  final String sensorName;
  final List<SensorPin> pins;

  const WiringDiagram({
    super.key,
    required this.board,
    required this.sensorName,
    required this.pins,
  });

  Widget buildPicture() {
    return AspectRatio(
      aspectRatio: _WiringPainter.canvasWidth / _WiringPainter.canvasHeight,
      child: CustomPaint(
        size: Size.infinite,
        painter: _WiringPainter(
          board: board,
          sensorName: sensorName,
          pins: pins,
        ),
      ),
    );
  }

  void openZoom(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => WiringDiagramZoomScreen(
          sensorName: sensorName,
          picture: buildPicture(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '배선 구조도 크게 보기',
      child: GestureDetector(
        onTap: () => openZoom(context),
        child: Container(
          decoration: BoxDecoration(
            color: Color(0xFFF7F7F9),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.black12),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              buildPicture(),
              Positioned(
                right: 8,
                bottom: 8,
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.zoom_in_rounded, size: 14, color: Colors.white),
                      SizedBox(width: 3),
                      Text(
                        '눌러서 확대',
                        style: appText(fontSize: 11, color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 배선 구조도를 전체 화면으로 크게 보는 화면. 두 손가락으로 확대·이동할 수 있다.
class WiringDiagramZoomScreen extends StatelessWidget {
  final String sensorName;
  final Widget picture;

  const WiringDiagramZoomScreen({
    super.key,
    required this.sensorName,
    required this.picture,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFF7F7F9),
      appBar: AppBar(
        backgroundColor: Color(0xFFF7F7F9),
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        foregroundColor: Colors.black87,
        centerTitle: true,
        toolbarHeight: AppTitle.toolbarHeight,
        title: AppTitle(subtitle: '$sensorName Wiring'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 6,
                boundaryMargin: EdgeInsets.all(80),
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.all(8),
                    child: picture,
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text(
                '두 손가락으로 벌려서 확대해요',
                style: appText(fontSize: 13, color: Colors.black45),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WiringPainter extends CustomPainter {
  // 그림은 항상 이 크기를 기준으로 그린다.
  static const double canvasWidth = 640;
  static const double canvasHeight = 380;

  static const Color boardColor = Color(0xFF00979D);
  static const Color sensorColor = Color(0xFF1F3B73);
  static const Color breadboardColor = Color(0xFFF1F0EA);

  // 빵판 칸 위치
  static const int columnCount = 22;
  static const double firstColumnX = 296;
  static const double columnGap = 15;
  static const List<double> rowY = [
    92, 104, 116, 128, 140, // a~e
    176, 188, 200, 212, 224, // f~j
  ];
  static const double plusRailY = 244;
  static const double minusRailY = 256;
  static const double sensorPinRowY = 104; // b행: 센서 다리가 꽂히는 곳
  static const double signalRowY = 140; // e행: 신호선이 꽂히는 곳
  static const double partRowY = 200; // h행: 부품이 있을 때 선이 꽂히는 곳

  // 보드 핀 위치
  static const double topHeaderY = 76;
  static const double bottomHeaderY = 324;

  final String board;
  final String sensorName;
  final List<SensorPin> pins;

  _WiringPainter({
    required this.board,
    required this.sensorName,
    required this.pins,
  });

  static double columnX(int column) => firstColumnX + column * columnGap;

  /// 보드 그림에 있는 핀의 위치. 모르는 이름이면 null.
  static Offset? boardPinOffset(String name) {
    final pin = name.trim().toUpperCase().replaceAll(' ', '');
    final digital = RegExp(r'^D?(\d{1,2})$').firstMatch(pin);
    if (digital != null) {
      final number = int.parse(digital.group(1)!);
      if (number <= 13) return Offset(96 + (13 - number) * 11, topHeaderY);
    }
    final analog = RegExp(r'^A(\d)$').firstMatch(pin);
    if (analog != null) {
      final number = int.parse(analog.group(1)!);
      if (number <= 5) return Offset(160 + number * 13, bottomHeaderY);
    }
    if (pin == '3.3V' || pin == '3V3') return Offset(96, bottomHeaderY);
    if (pin == '5V') return Offset(108, bottomHeaderY);
    if (pin == 'GND') return Offset(120, bottomHeaderY);
    return null;
  }

  static bool isPower(String name) {
    final pin = name.trim().toUpperCase();
    return pin == '5V' || pin == '3.3V' || pin == '3V3';
  }

  static bool isGround(String name) => name.trim().toUpperCase() == 'GND';

  static Color wireColorOf(String name) {
    switch (name) {
      case 'red':
        return Color(0xFFE53935);
      case 'black':
        return Color(0xFF222222);
      case 'green':
        return Color(0xFF43A047);
      case 'blue':
        return Color(0xFF1E88E5);
      case 'orange':
        return Color(0xFFFB8C00);
      case 'white':
        return Color(0xFFFFFFFF);
      default:
        return Color(0xFFFDD835);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / canvasWidth, size.height / canvasHeight);

    drawBreadboard(canvas);
    drawArduino(canvas);

    // 센서 다리가 꽂히는 빵판 칸
    final spacing = pins.length <= 5 ? 2 : 1;
    final int span = math.max(0, pins.length - 1) * spacing;
    final int startColumn = (12 - span / 2)
        .round()
        .clamp(3, math.max(3, columnCount - 1 - span))
        .toInt();
    final pinX = [
      for (var i = 0; i < pins.length; i++) columnX(startColumn + i * spacing),
    ];

    // 1) 보드 → 전원줄 (5V/3.3V는 + 줄, GND는 - 줄). 같은 줄은 한 번만 잇는다.
    var hasPowerWire = false;
    var hasGroundWire = false;
    for (final pin in pins) {
      final from = boardPinOffset(pin.arduinoPin);
      if (from == null) continue;
      if (isPower(pin.arduinoPin) && !hasPowerWire) {
        hasPowerWire = true;
        drawRailWire(canvas, from, Offset(columnX(0), plusRailY), 'red', 0);
      } else if (isGround(pin.arduinoPin) && !hasGroundWire) {
        hasGroundWire = true;
        drawRailWire(
            canvas, from, Offset(columnX(1), minusRailY), 'black', 1);
      }
    }

    // 2) 전원줄 → 센서 줄 점퍼선, 신호선, 부품
    final parts = <String>[];
    var signalIndex = 0;
    for (var i = 0; i < pins.length; i++) {
      final pin = pins[i];
      final x = pinX[i];
      final hasPart = pin.part.isNotEmpty;
      final landingY = hasPart ? partRowY : signalRowY;

      if (isPower(pin.arduinoPin) || isGround(pin.arduinoPin)) {
        final railY = isPower(pin.arduinoPin) ? plusRailY : minusRailY;
        drawJumper(canvas, Offset(x, railY), Offset(x, landingY),
            pin.wireColor);
      } else {
        final from = boardPinOffset(pin.arduinoPin) ?? Offset(246, 200);
        drawSignalWire(
            canvas, from, Offset(x, landingY), pin.wireColor, signalIndex++);
      }

      if (hasPart) {
        parts.add('${pin.part} (${pin.sensorPin} 선)');
        drawResistor(canvas, x, parts.length);
      }
    }

    // 3) 센서 (다리는 b행에 꽂힌다)
    drawSensor(canvas, pinX, spacing);

    // 4) 쓰는 보드 핀 이름표
    drawUsedPinLabels(canvas);

    // 5) 부품 설명 (빵판 아래 빈 곳)
    for (var i = 0; i < parts.length && i < 4; i++) {
      final y = 290.0 + i * 20;
      drawBadge(canvas, Offset(340, y), i + 1);
      drawText(canvas, parts[i], Offset(352, y), 11,
          color: Colors.black87, bold: true, alignLeft: true, maxWidth: 270);
    }

    canvas.restore();
  }

  void drawBreadboard(Canvas canvas) {
    final rect = Rect.fromLTRB(280, 40, 628, 268);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(8)),
      Paint()..color = breadboardColor,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(8)),
      Paint()
        ..color = Colors.black26
        ..style = PaintingStyle.stroke,
    );

    // 가운데 홈
    canvas.drawRect(
      Rect.fromLTRB(284, 153, 624, 163),
      Paint()..color = Color(0xFFDCDAD2),
    );

    // 전원줄 표시선 (+ 빨강, - 파랑)
    final railPaint = Paint()..strokeWidth = 1.5;
    for (final y in [54.0, plusRailY]) {
      canvas.drawLine(Offset(290, y - 7), Offset(618, y - 7),
          railPaint..color = Color(0xFFE53935));
    }
    for (final y in [66.0, minusRailY]) {
      canvas.drawLine(Offset(290, y + 7), Offset(618, y + 7),
          railPaint..color = Color(0xFF1E88E5));
    }
    drawText(canvas, '+', Offset(286, plusRailY), 10,
        color: Color(0xFFE53935), center: true);
    drawText(canvas, '−', Offset(286, minusRailY), 10,
        color: Color(0xFF1E88E5), center: true);

    // 구멍
    final hole = Paint()..color = Color(0xFF9E9B90);
    for (var c = 0; c < columnCount; c++) {
      final x = columnX(c);
      for (final y in rowY) {
        canvas.drawRect(Rect.fromCenter(center: Offset(x, y), width: 4, height: 4), hole);
      }
      // 전원줄 구멍은 5개마다 한 칸씩 비운다.
      if (c % 6 != 5) {
        for (final y in [54.0, 66.0, plusRailY, minusRailY]) {
          canvas.drawRect(Rect.fromCenter(center: Offset(x, y), width: 4, height: 4), hole);
        }
      }
    }

    // 행 이름
    const rowNames = ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h', 'i', 'j'];
    for (var r = 0; r < rowY.length; r++) {
      drawText(canvas, rowNames[r], Offset(286, rowY[r]), 7,
          color: Colors.black38, center: true);
    }
  }

  void drawArduino(Canvas canvas) {
    final rect = Rect.fromLTRB(16, 60, 246, 340);
    // USB 단자와 전원 잭
    canvas.drawRect(Rect.fromLTWH(4, 96, 36, 40), Paint()..color = Color(0xFFB0B4B8));
    canvas.drawRect(Rect.fromLTWH(4, 250, 30, 46), Paint()..color = Color(0xFF222222));

    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(12)),
      Paint()..color = boardColor,
    );

    // 칩
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(110, 215, 90, 30), Radius.circular(3)),
      Paint()..color = Color(0xFF263238),
    );

    drawText(canvas, 'ARDUINO', Offset(140, 168), 18, bold: true, center: true);
    drawText(canvas, board, Offset(140, 190), 11,
        center: true, maxWidth: 200, color: Colors.white70);

    // 핀 헤더
    final header = Paint()..color = Color(0xFF111111);
    canvas.drawRect(Rect.fromLTRB(90, 70, 245, 82), header);
    canvas.drawRect(Rect.fromLTRB(90, 318, 138, 330), header);
    canvas.drawRect(Rect.fromLTRB(154, 318, 231, 330), header);

    for (var n = 0; n <= 13; n++) {
      final at = boardPinOffset('D$n')!;
      drawPinHole(canvas, at);
      drawText(canvas, '$n', Offset(at.dx, 90), 6.5, center: true);
    }
    final bottomNames = ['3.3V', '5V', 'GND', 'A0', 'A1', 'A2', 'A3', 'A4', 'A5'];
    for (final name in bottomNames) {
      final at = boardPinOffset(name)!;
      drawPinHole(canvas, at);
      drawText(canvas, name == '3.3V' ? '3V3' : name, Offset(at.dx, 310), 6,
          center: true);
    }
    // 두 번째 GND (모양만)
    drawPinHole(canvas, Offset(132, bottomHeaderY));
    drawText(canvas, 'GND', Offset(132, 302), 6, center: true);
    drawText(canvas, 'DIGITAL', Offset(168, 100), 8, center: true, color: Colors.white70);
    drawText(canvas, 'POWER', Offset(114, 290), 8, center: true, color: Colors.white70);
    drawText(canvas, 'ANALOG IN', Offset(192, 290), 8, center: true, color: Colors.white70);
  }

  void drawPinHole(Canvas canvas, Offset at) {
    canvas.drawRect(
      Rect.fromCenter(center: at, width: 7, height: 7),
      Paint()..color = Color(0xFF333333),
    );
  }

  /// 보드 핀에서 전원줄까지 가는 전선. 보드 아래로 나와 오른쪽으로 간 뒤 위로 꺾여 꽂힌다.
  /// 5V와 GND 선이 겹치지 않게 [lane]마다 아래쪽 높이를 다르게 한다.
  void drawRailWire(
      Canvas canvas, Offset from, Offset to, String color, int lane) {
    final laneY = 356.0 + lane * 10;
    drawPolyline(canvas, [
      from,
      Offset(from.dx, laneY),
      Offset(to.dx, laneY),
      to,
    ], color);
  }

  /// 보드 핀에서 빵판 구멍까지 가는 신호선. 가로·세로 직선으로만 꺾는다.
  ///
  /// 핀 → 보드 위(또는 아래) 길 → 보드와 빵판 사이 틈 → 꽂을 줄 바로 아래 길 → 구멍.
  /// 선이 여러 개면 [spread]마다 길을 조금씩 옮겨 겹치지 않게 한다.
  void drawSignalWire(
      Canvas canvas, Offset from, Offset to, String color, int spread) {
    final fromBottom = from.dy > 200;
    final outerY = fromBottom ? 344.0 + spread * 4 : 52.0 - spread * 7;
    final gapX = 256.0 + (spread % 4) * 6;
    final approachY = to.dy + 5 + (spread % 2) * 6;
    drawPolyline(canvas, [
      from,
      Offset(from.dx, outerY),
      Offset(gapX, outerY),
      Offset(gapX, approachY),
      Offset(to.dx, approachY),
      to,
    ], color);
  }

  void drawPolyline(Canvas canvas, List<Offset> points, String color) {
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    strokeWire(canvas, path, color);
    drawWireEnd(canvas, points.first);
    drawWireEnd(canvas, points.last);
  }

  /// 빵판 위의 곧은 점퍼선.
  void drawJumper(Canvas canvas, Offset from, Offset to, String color) {
    final path = Path()
      ..moveTo(from.dx, from.dy)
      ..lineTo(to.dx, to.dy);
    strokeWire(canvas, path, color);
    drawWireEnd(canvas, from);
    drawWireEnd(canvas, to);
  }

  void strokeWire(Canvas canvas, Path path, String color) {
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = wireColorOf(color)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  void drawWireEnd(Canvas canvas, Offset at) {
    canvas.drawCircle(at, 3, Paint()..color = Color(0xFF555555));
  }

  /// 빵판 가운데 홈을 건너 꽂힌 저항 (f행 ↔ e행).
  void drawResistor(Canvas canvas, double x, int number) {
    canvas.drawLine(
      Offset(x, signalRowY),
      Offset(x, rowY[5]),
      Paint()
        ..color = Color(0xFF9E9E9E)
        ..strokeWidth = 1.5,
    );
    final body = Rect.fromCenter(center: Offset(x, 158), width: 9, height: 22);
    canvas.drawRRect(
      RRect.fromRectAndRadius(body, Radius.circular(4)),
      Paint()..color = Color(0xFFE8D2A6),
    );
    final stripes = [Color(0xFF8D4B2B), Colors.black, Color(0xFFFB8C00)];
    for (var i = 0; i < stripes.length; i++) {
      canvas.drawRect(
        Rect.fromLTWH(body.left, body.top + 4 + i * 5, body.width, 2.2),
        Paint()..color = stripes[i],
      );
    }
    drawBadge(canvas, Offset(x + 11, 158), number);
  }

  /// 부품 번호 동그라미. 아래 설명과 짝을 맞춘다.
  void drawBadge(Canvas canvas, Offset center, int number) {
    canvas.drawCircle(center, 6.5, Paint()..color = Color(0xFF6D4C41));
    drawText(canvas, '$number', center, 8, bold: true, center: true);
  }

  void drawSensor(Canvas canvas, List<double> pinX, int spacing) {
    final centerX = pinX.isEmpty ? columnX(12) : (pinX.first + pinX.last) / 2;
    final width = math.max(110.0, (pinX.isEmpty ? 0 : pinX.last - pinX.first) + 36);
    final body = Rect.fromLTRB(centerX - width / 2, 6, centerX + width / 2, 88);

    // 다리
    for (final x in pinX) {
      canvas.drawLine(
        Offset(x, body.bottom),
        Offset(x, sensorPinRowY),
        Paint()
          ..color = Color(0xFFC9A227)
          ..strokeWidth = 2.5,
      );
      canvas.drawCircle(Offset(x, sensorPinRowY), 2.5, Paint()..color = Color(0xFFC9A227));
    }

    canvas.drawRRect(
      RRect.fromRectAndRadius(body, Radius.circular(8)),
      Paint()..color = sensorColor,
    );
    drawText(canvas, sensorName, Offset(centerX, 22), 12,
        bold: true, center: true, maxWidth: width - 10);

    for (var i = 0; i < pins.length; i++) {
      final name = pins[i].sensorPin;
      if (spacing >= 2) {
        drawText(canvas, name, Offset(pinX[i], 76), 8,
            center: true, maxWidth: columnGap * spacing - 1);
      } else {
        // 칸이 좁으면 세로로 쓴다.
        canvas.save();
        canvas.translate(pinX[i], 78);
        canvas.rotate(-math.pi / 2);
        drawText(canvas, name, Offset(0, 0), 7, alignLeft: true, maxWidth: 40);
        canvas.restore();
      }
    }
  }

  /// 쓰는 보드 핀에 큰 이름표를 붙인다. 겹치지 않게 두 줄로 번갈아 놓는다.
  void drawUsedPinLabels(Canvas canvas) {
    final used = <String, SensorPin>{};
    for (final pin in pins) {
      if (boardPinOffset(pin.arduinoPin) != null) {
        used.putIfAbsent(pin.arduinoPin.toUpperCase(), () => pin);
      }
    }
    final entries = used.values.toList()
      ..sort((a, b) => boardPinOffset(a.arduinoPin)!
          .dx
          .compareTo(boardPinOffset(b.arduinoPin)!.dx));

    var topIndex = 0;
    var bottomIndex = 0;
    for (final pin in entries) {
      final at = boardPinOffset(pin.arduinoPin)!;
      canvas.drawCircle(
        at,
        6,
        Paint()
          ..color = Color(0xFFFFEB3B)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      final isTop = at.dy < 200;
      final row = isTop ? topIndex++ : bottomIndex++;
      final labelY = isTop ? 118.0 + (row % 2) * 20 : 272.0 - (row % 2) * 20;
      canvas.drawLine(
        at,
        Offset(at.dx, labelY),
        Paint()
          ..color = Colors.white54
          ..strokeWidth = 1,
      );
      drawLabel(canvas, pin.arduinoPin, Offset(at.dx, labelY), 11);
    }
  }

  /// 흰 바탕의 둥근 이름표.
  void drawLabel(Canvas canvas, String text, Offset at, double fontSize,
      {bool alignLeft = false}) {
    final painter = textPainter(text, fontSize, Colors.black87, true, 120);
    final width = painter.width + 10;
    final left = alignLeft ? at.dx : at.dx - width / 2;
    final rect = Rect.fromLTWH(left, at.dy - painter.height / 2 - 2, width,
        painter.height + 4);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(6)),
      Paint()..color = Colors.white,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(6)),
      Paint()
        ..color = Colors.black26
        ..style = PaintingStyle.stroke,
    );
    painter.paint(canvas, Offset(left + 5, rect.top + 2));
  }

  TextPainter textPainter(
      String text, double fontSize, Color color, bool bold, double maxWidth) {
    return TextPainter(
      text: TextSpan(
        text: text,
        style: appText(
          color: color,
          fontSize: fontSize,
          fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
        ),
      ),
      maxLines: 1,
      ellipsis: '…',
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: maxWidth);
  }

  void drawText(
    Canvas canvas,
    String text,
    Offset anchor,
    double fontSize, {
    Color color = Colors.white,
    bool bold = false,
    bool center = false,
    bool alignLeft = false,
    double maxWidth = 200,
  }) {
    final painter = textPainter(text, fontSize, color, bold, maxWidth);
    var dx = anchor.dx;
    if (center) dx -= painter.width / 2;
    if (!center && !alignLeft) dx -= painter.width;
    painter.paint(canvas, Offset(dx, anchor.dy - painter.height / 2));
  }

  @override
  bool shouldRepaint(_WiringPainter oldDelegate) =>
      oldDelegate.board != board ||
      oldDelegate.sensorName != sensorName ||
      oldDelegate.pins != pins;
}
