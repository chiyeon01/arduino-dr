import 'dart:math' as math;

import 'package:arduino_checker/constants/colors.dart';
import 'package:flutter/material.dart';

/// 화면 뒤에 깔리는 은은한 배경.
///
/// 옅은 점 격자 위에, 오른쪽 위와 왼쪽 아래 모서리에서 회로 기판의 선(트레이스)이
/// 뻗어 나온다. 글자를 가리지 않게 아주 옅은 메인 색으로만 그린다.
class AppBackground extends StatelessWidget {
  final Widget child;

  /// true면 배경의 회로 선을 따라 그라데이션 빛이 천천히 흐른다. (AI가 분석하는 동안)
  /// 새 그림을 더하지 않고, 이미 있는 회로 선만 은은하게 빛나게 한다.
  final bool glowing;

  const AppBackground({super.key, required this.child, this.glowing = false});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(painter: _CircuitPainter(mainColor)),
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedSwitcher(
              duration: Duration(milliseconds: 700),
              child: glowing
                  ? _TraceGlow(key: ValueKey('glow'), color: mainColor)
                  : SizedBox.shrink(),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// 회로 선 하나: 선 모양과 끝의 동그란 패드 위치.
typedef _Trace = ({Path path, Offset end});

/// 배경 회로 선의 모양. 매번 같은 모양이 나오도록 씨앗을 고정한다.
/// 배경 그림과 빛나는 효과가 같은 선을 쓰도록 한곳에서 만든다.
List<_Trace> _circuitTraces(Size size) {
  final random = math.Random(7);
  final result = <_Trace>[];

  void traces({required bool fromRight}) {
    final count = 7;
    final bandTop = fromRight ? 0.0 : size.height * 0.72;
    final bandHeight = size.height * 0.26;
    for (var i = 0; i < count; i++) {
      final y = bandTop + bandHeight * (i + 0.5) / count;
      final run1 = size.width * (0.08 + random.nextDouble() * 0.18);
      // 꺾이는 길이를 줄 간격보다 짧게 해서 옆 선과 겹치지 않게 한다.
      final diagonal = bandHeight / count * 0.7;
      final run2 = size.width * (0.04 + random.nextDouble() * 0.14);
      final dir = fromRight ? -1.0 : 1.0;
      final bend = fromRight ? 1.0 : -1.0; // 오른쪽 위는 아래로, 왼쪽 아래는 위로 꺾는다.

      final start = Offset(fromRight ? size.width : 0, y);
      final p1 = start.translate(dir * run1, 0);
      final p2 = p1.translate(dir * diagonal, bend * diagonal);
      final end = p2.translate(dir * run2, 0);

      result.add((
        path: Path()
          ..moveTo(start.dx, start.dy)
          ..lineTo(p1.dx, p1.dy)
          ..lineTo(p2.dx, p2.dy)
          ..lineTo(end.dx, end.dy),
        end: end,
      ));
    }
  }

  traces(fromRight: true);
  traces(fromRight: false);
  return result;
}

/// 기존 회로 선 위에 겹쳐, 그라데이션 빛이 선을 따라 흐르게 한다.
class _TraceGlow extends StatefulWidget {
  final Color color;

  const _TraceGlow({super.key, required this.color});

  @override
  State<_TraceGlow> createState() => _TraceGlowState();
}

class _TraceGlowState extends State<_TraceGlow>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 3200),
  )..repeat();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: _GlowPainter(widget.color, controller),
        size: Size.infinite,
      ),
    );
  }
}

class _GlowPainter extends CustomPainter {
  final Color color;
  final Animation<double> animation;

  _GlowPainter(this.color, this.animation) : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = animation.value;
    final light = Color.lerp(color, Colors.white, 0.45)!;
    final warm = Color.lerp(color, Color(0xFFFF9E80), 0.6)!;

    // 화면 너비만큼의 그라데이션 띠가 오른쪽에서 왼쪽 위·아래 선을 따라 흘러간다.
    final shift = t * size.width;
    final shader = LinearGradient(
      colors: [
        color.withValues(alpha: 0),
        color.withValues(alpha: 0.55),
        warm.withValues(alpha: 0.65),
        light.withValues(alpha: 0.45),
        color.withValues(alpha: 0),
      ],
      stops: [0, 0.3, 0.5, 0.7, 1],
      tileMode: TileMode.repeated,
      transform: _Slide(shift),
    ).createShader(Rect.fromLTWH(0, 0, size.width * 0.9, size.height));

    // 숨 쉬듯 밝아졌다 어두워진다.
    final breath = 0.75 + 0.25 * math.sin(t * 2 * math.pi);

    final halo = Paint()
      ..shader = shader
      ..color = Colors.white.withValues(alpha: 0.5 * breath)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 4);
    final core = Paint()
      ..shader = shader
      ..color = Colors.white.withValues(alpha: 0.75 * breath)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    for (final trace in _circuitTraces(size)) {
      canvas.drawPath(trace.path, halo);
      canvas.drawPath(trace.path, core);
      canvas.drawCircle(trace.end, 3.2, core);
    }
  }

  @override
  bool shouldRepaint(_GlowPainter oldDelegate) => false;
}

class _Slide extends GradientTransform {
  final double dx;

  const _Slide(this.dx);

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(dx, 0, 0);
}

class _CircuitPainter extends CustomPainter {
  final Color color;

  _CircuitPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    // 1) 모서리의 부드러운 빛
    for (final (center, radius) in [
      (Offset(size.width, 0), size.width * 0.9),
      (Offset(0, size.height), size.width * 0.8),
    ]) {
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [color.withValues(alpha: 0.09), color.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: center, radius: radius)),
      );
    }

    // 2) 점 격자
    const gap = 24.0;
    final dot = Paint()..color = color.withValues(alpha: 0.07);
    for (var y = gap / 2; y < size.height; y += gap) {
      for (var x = gap / 2; x < size.width; x += gap) {
        canvas.drawCircle(Offset(x, y), 1, dot);
      }
    }

    // 3) 회로 선. 매번 같은 모양이 나오도록 씨앗을 고정한다.
    final line = Paint()
      ..color = color.withValues(alpha: 0.10)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final pad = Paint()
      ..color = color.withValues(alpha: 0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (final trace in _circuitTraces(size)) {
      canvas.drawPath(trace.path, line);
      canvas.drawCircle(trace.end, 3.2, pad);
    }
  }

  @override
  bool shouldRepaint(_CircuitPainter oldDelegate) => oldDelegate.color != color;
}
