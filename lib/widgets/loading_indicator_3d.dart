import 'dart:math' as math;

import 'package:arduino_checker/constants/colors.dart';
import 'package:flutter/material.dart';

/// 살짝 입체감 있는 원형 로딩 표시.
///
/// 볼록한 흰 원판 위에 오목한 홈(트랙)이 파여 있고,
/// 그 홈을 따라 그라데이션 호가 빙글빙글 돈다.
class LoadingIndicator3D extends StatefulWidget {
  final double size;
  final Color? color;

  const LoadingIndicator3D({super.key, this.size = 72, this.color});

  @override
  State<LoadingIndicator3D> createState() => _LoadingIndicator3DState();
}

class _LoadingIndicator3DState extends State<LoadingIndicator3D>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 1100),
  )..repeat();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? mainColor;
    final size = widget.size;

    return Semantics(
      label: '불러오는 중',
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          // 위는 밝고 아래는 살짝 어두운 볼록한 원판
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.white, Color.lerp(Colors.white, color, 0.08)!],
          ),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.15),
              blurRadius: size * 0.22,
              offset: Offset(0, size * 0.08),
            ),
            BoxShadow(
              color: Colors.white,
              blurRadius: size * 0.1,
              offset: Offset(-size * 0.04, -size * 0.04),
            ),
          ],
        ),
        child: RotationTransition(
          turns: controller,
          child: CustomPaint(painter: _RingPainter(color)),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final Color color;

  _RingPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.11;
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - stroke * 1.2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // 오목하게 파인 홈
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = color.withValues(alpha: 0.10),
    );
    canvas.drawCircle(
      center.translate(0, stroke * 0.12),
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke * 0.5
        ..color = Colors.black.withValues(alpha: 0.05)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, stroke * 0.3),
    );

    // 꼬리는 투명하고 머리로 갈수록 진해지는 호.
    // 둥근 끝(cap)이 그라데이션 밖으로 삐져나오지 않게, 호는 cap 두께만큼 안쪽에서 시작하고
    // 그라데이션은 머리 cap까지 덮도록 조금 더 길게 잡는다.
    const sweep = math.pi * 1.4;
    final capAngle = (stroke / 2) / radius;
    final dark = Color.lerp(color, Colors.black, 0.2)!;
    Shader arcShader(double opacity) => SweepGradient(
          startAngle: 0,
          endAngle: sweep + capAngle,
          colors: [
            color.withValues(alpha: 0),
            color.withValues(alpha: opacity),
            dark.withValues(alpha: opacity),
          ],
          stops: [0, 0.65, 1],
          tileMode: TileMode.decal,
        ).createShader(rect);

    // 호 아래 그림자도 같은 그라데이션을 써서 꼬리 쪽에 그림자만 남지 않게 한다.
    canvas.drawArc(
      rect.shift(Offset(0, stroke * 0.3)),
      capAngle,
      sweep - capAngle,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..shader = arcShader(0.25)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, stroke * 0.35),
    );
    canvas.drawArc(
      rect,
      capAngle,
      sweep - capAngle,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..shader = arcShader(1),
    );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) => oldDelegate.color != color;
}
