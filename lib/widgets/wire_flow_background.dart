import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:arduino_checker/constants/colors.dart';
import 'package:flutter/material.dart';

/// AI가 분석하는 동안 화면 뒤에 깔리는 움직이는 전선 배경.
///
/// 화면을 가로지르는 전선 여러 가닥이 천천히 물결치고,
/// 전선을 따라 그라데이션 색이 흘러가며, 작은 빛(전류)이 전선을 타고 지나간다.
/// 글자를 가리지 않게 옅게 그린다.
class WireFlowBackground extends StatefulWidget {
  /// 전체 진하기. 0~1
  final double opacity;

  const WireFlowBackground({super.key, this.opacity = 0.55});

  @override
  State<WireFlowBackground> createState() => _WireFlowBackgroundState();
}

class _WireFlowBackgroundState extends State<WireFlowBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(
    vsync: this,
    duration: Duration(seconds: 6),
  )..repeat();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: Opacity(
          opacity: widget.opacity,
          child: CustomPaint(
            painter: WireFlowPainter(controller),
            size: Size.infinite,
          ),
        ),
      ),
    );
  }
}

class WireFlowPainter extends CustomPainter {
  final Animation<double> animation;

  WireFlowPainter(this.animation) : super(repaint: animation);

  /// 전선마다: 세로 위치(0~1), 물결 높이, 물결 속도, 굵기, 색 묶음
  static final List<(double, double, double, double, List<Color>)> wires = [
    (0.10, 0.05, 1.0, 2.4, [mainColor, Color(0xFFFF8A65), Color(0xFFFFC107)]),
    (0.22, 0.07, -1.0, 1.6, [Color(0xFF7E57C2), mainColor, Color(0xFFFF80AB)]),
    (
      0.36,
      0.04,
      2.0,
      2.0,
      [Color(0xFF26A69A), Color(0xFF42A5F5), Color(0xFF7E57C2)],
    ),
    (0.50, 0.06, -1.0, 2.8, [mainColor, Color(0xFFFF80AB), Color(0xFFFFB74D)]),
    (
      0.64,
      0.05,
      1.0,
      1.6,
      [Color(0xFFFFC107), Color(0xFF66BB6A), Color(0xFF26A69A)],
    ),
    (0.78, 0.07, -2.0, 2.2, [Color(0xFF42A5F5), Color(0xFF7E57C2), mainColor]),
    (0.90, 0.04, 1.0, 1.8, [Color(0xFFFF8A65), mainColor, Color(0xFF7E57C2)]),
  ];

  Path wirePath(Size size, int index, double t) {
    final (yRatio, wave, speed, _, _) = wires[index];
    final y = size.height * yRatio;
    final amp = size.height * wave;
    final phase = t * 2 * math.pi * speed + index;
    final path = Path()..moveTo(-20, y + math.sin(phase) * amp * 0.4);
    path.cubicTo(
      size.width * 0.30,
      y + math.sin(phase + 1.2) * amp,
      size.width * 0.70,
      y - math.sin(phase + 2.1) * amp,
      size.width + 20,
      y + math.cos(phase) * amp * 0.4,
    );
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = animation.value;

    for (var i = 0; i < wires.length; i++) {
      final (_, _, speed, width, colors) = wires[i];
      final path = wirePath(size, i, t);

      // 색이 전선을 따라 흐르도록 그라데이션을 옆으로 밀어준다.
      final shift = (speed > 0 ? t : -t) * size.width;
      final shader = ui.Gradient.linear(
        Offset(shift, 0),
        Offset(shift + size.width * 0.8, 0),
        [...colors, colors.first],
        [0, 0.35, 0.7, 1],
        TileMode.repeated,
      );

      // 은은한 번짐 + 본선
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width * 4
          ..strokeCap = StrokeCap.round
          ..shader = shader
          ..color = Colors.white.withValues(alpha: 0.18)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, width * 2.5),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..shader = shader,
      );

      // 전선을 타고 지나가는 작은 빛
      for (final metric in path.computeMetrics()) {
        final progress = ((speed > 0 ? t : 1 - t) * speed.abs() + i * 0.37) % 1;
        final tangent = metric.getTangentForOffset(metric.length * progress);
        if (tangent == null) continue;
        canvas.drawCircle(
          tangent.position,
          width * 3.2,
          Paint()
            ..color = colors[1].withValues(alpha: 0.35)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, width * 3),
        );
        canvas.drawCircle(
          tangent.position,
          width * 1.1,
          Paint()..color = Colors.white.withValues(alpha: 0.9),
        );
      }
    }
  }

  @override
  bool shouldRepaint(WireFlowPainter oldDelegate) => false;
}
