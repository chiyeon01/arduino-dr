import 'dart:async';
import 'dart:math' as math;

import 'package:arduino_checker/constants/colors.dart';
import 'package:arduino_checker/constants/fonts.dart';
import 'package:flutter/material.dart';

/// 홈 화면 위쪽의 태그들. [interval]마다 다음 태그가 선택된다.
///
/// 선택 표시는 물방울처럼 움직인다. 앞쪽 끝이 먼저 늘어나 다음 태그에 닿고,
/// 늘어난 가운데가 잘록해졌다가, 뒤쪽 끝이 따라와 동그랗게 모인다.
/// 태그를 누르면 그 태그로 바로 옮겨간다.
class GooTags extends StatefulWidget {
  final List<String> tags;
  final Duration interval;

  const GooTags({
    super.key,
    required this.tags,
    this.interval = const Duration(seconds: 3),
  });

  @override
  State<GooTags> createState() => _GooTagsState();
}

class _GooTagsState extends State<GooTags> with SingleTickerProviderStateMixin {
  final stackKey = GlobalKey();
  late final tagKeys = [for (final _ in widget.tags) GlobalKey()];
  late final AnimationController controller = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 750),
  );

  int from = 0;
  int to = 0;
  Timer? timer;

  /// 태그들의 위치. 첫 화면을 그린 뒤에 잰다.
  List<Rect>? rects;

  @override
  void initState() {
    super.initState();
    startTimer();
    WidgetsBinding.instance.addPostFrameCallback((_) => measure());
  }

  void startTimer() {
    timer?.cancel();
    timer = Timer.periodic(widget.interval, (_) {
      moveTo((to + 1) % widget.tags.length);
    });
  }

  void moveTo(int index) {
    if (index == to && !controller.isAnimating) return;
    setState(() {
      from = to;
      to = index;
    });
    controller.forward(from: 0);
  }

  void measure() {
    if (!mounted) return;
    final stackBox = stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (stackBox == null || !stackBox.hasSize) return;
    final measured = <Rect>[];
    for (final key in tagKeys) {
      final box = key.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return;
      final topLeft = box.localToGlobal(Offset.zero, ancestor: stackBox);
      measured.add(topLeft & box.size);
    }
    setState(() => rects = measured);
  }

  @override
  void dispose() {
    timer?.cancel();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final pill = rects == null
              ? null
              : _gooPill(rects![from], rects![to], controller.value);

          return Stack(
            key: stackKey,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _GooPainter(rects: rects, pill: pill, color: mainColor),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < widget.tags.length; i++) ...[
                    if (i > 0) SizedBox(width: 8),
                    GestureDetector(
                      key: tagKeys[i],
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        moveTo(i);
                        startTimer();
                      },
                      child: Padding(
                        padding:
                            EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        child: Text(
                          '# ${widget.tags[i]}',
                          style: appText(
                            color: Color.lerp(
                              mainColor,
                              Colors.white,
                              coverage(i, pill),
                            ),
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  /// 선택 물방울이 i번 태그를 얼마나 덮고 있는지 (0~1). 글자색을 바꿀 때 쓴다.
  double coverage(int i, _Pill? pill) {
    final rects = this.rects;
    if (rects == null || pill == null) return i == to ? 1 : 0;
    final rect = rects[i];
    final overlap = math.min(rect.right, pill.right) - math.max(rect.left, pill.left);
    return (overlap / rect.width).clamp(0.0, 1.0);
  }
}

/// 물방울 모양의 선택 표시.
class _Pill {
  final double left;
  final double right;
  final double top;
  final double bottom;

  /// 가운데가 잘록해지는 정도 (픽셀).
  final double pinch;

  const _Pill(this.left, this.right, this.top, this.bottom, this.pinch);
}

/// a 태그에서 b 태그로 옮겨가는 중간(t)의 물방울 모양.
_Pill _gooPill(Rect a, Rect b, double t) {
  if (a == b || t >= 1) return _Pill(b.left, b.right, b.top, b.bottom, 0);

  final movingRight = b.center.dx > a.center.dx;
  // 앞쪽 끝은 먼저 빠르게, 뒤쪽 끝은 조금 늦게 따라온다.
  final lead = Curves.easeOutCubic.transform(t);
  final trail = Curves.easeInOutCubic.transform(((t - 0.18) / 0.82).clamp(0.0, 1.0));

  final left = movingRight
      ? _lerp(a.left, b.left, trail)
      : _lerp(a.left, b.left, lead);
  final right = movingRight
      ? _lerp(a.right, b.right, lead)
      : _lerp(a.right, b.right, trail);

  // 원래 너비보다 늘어난 만큼 가운데를 잘록하게 만든다.
  final restWidth = _lerp(a.width, b.width, t);
  final stretch = ((right - left - restWidth) / 80).clamp(0.0, 1.0);
  final height = a.height;
  return _Pill(left, right, a.top, a.top + height, stretch * height * 0.32);
}

double _lerp(double a, double b, double t) => a + (b - a) * t;

class _GooPainter extends CustomPainter {
  final List<Rect>? rects;
  final _Pill? pill;
  final Color color;

  _GooPainter({required this.rects, required this.pill, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final rects = this.rects;
    if (rects == null) return;

    // 선택되지 않은 태그의 옅은 바탕
    final base = Paint()..color = color.withValues(alpha: 0.08);
    for (final rect in rects) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(rect.height / 2)),
        base,
      );
    }

    final pill = this.pill;
    if (pill == null) return;
    final path = pillPath(pill);
    canvas.drawShadow(path, color.withValues(alpha: 0.35), 2, false);
    canvas.drawPath(path, Paint()..color = color);
  }

  /// 양 끝은 반원, 위아래 변은 가운데가 안쪽으로 휜 곡선인 물방울 모양.
  Path pillPath(_Pill pill) {
    final height = pill.bottom - pill.top;
    final radius = height / 2;
    final left = pill.left;
    final right = math.max(pill.right, left + height);
    final midX = (left + right) / 2;

    return Path()
      ..moveTo(left + radius, pill.top)
      ..quadraticBezierTo(midX, pill.top + pill.pinch, right - radius, pill.top)
      ..arcToPoint(
        Offset(right - radius, pill.bottom),
        radius: Radius.circular(radius),
      )
      ..quadraticBezierTo(
          midX, pill.bottom - pill.pinch, left + radius, pill.bottom)
      ..arcToPoint(
        Offset(left + radius, pill.top),
        radius: Radius.circular(radius),
      )
      ..close();
  }

  @override
  bool shouldRepaint(_GooPainter oldDelegate) => true;
}
