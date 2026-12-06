import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 누르면 아래로 꾹 눌리는 입체 버튼.
///
/// 윗면(face) 아래에 진한 옆면(depth)이 깔려 있고,
/// 누르면 윗면이 [depth]만큼 내려가면서 그림자가 줄어든다.
/// 손을 떼면 다시 올라온 뒤 [onPressed]가 호출된다.
class Pressable3D extends StatefulWidget {
  final Widget child;
  final VoidCallback? onPressed;
  final BorderRadius borderRadius;
  final Color? faceColor;
  final Gradient? faceGradient;
  final BoxBorder? border;
  final Color depthColor;
  final Color shadowColor;
  final double depth;

  const Pressable3D({
    super.key,
    required this.child,
    required this.onPressed,
    required this.depthColor,
    this.borderRadius = const BorderRadius.all(Radius.circular(16)),
    this.faceColor,
    this.faceGradient,
    this.border,
    this.shadowColor = Colors.black26,
    this.depth = 3,
  });

  @override
  State<Pressable3D> createState() => _Pressable3DState();
}

class _Pressable3DState extends State<Pressable3D>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 90),
    reverseDuration: Duration(milliseconds: 260),
  );
  late final Animation<double> press = CurvedAnimation(
    parent: controller,
    curve: Curves.easeOut,
    reverseCurve: Curves.easeOutCubic,
  );

  bool get isEnabled => widget.onPressed != null;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void onTapDown(TapDownDetails details) {
    HapticFeedback.lightImpact();
    controller.forward();
  }

  Future<void> onTapUp(TapUpDetails details) async {
    // 짧게 톡 눌러도 끝까지 눌리는 모습이 보이도록 기다린 뒤 올린다.
    if (controller.status == AnimationStatus.forward) {
      await controller.forward();
    }
    if (!mounted) return;
    await controller.reverse();
    if (mounted) widget.onPressed?.call();
  }

  void onTapCancel() {
    controller.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final depth = isEnabled ? widget.depth : widget.depth * 0.4;

    return Semantics(
      button: true,
      enabled: isEnabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: isEnabled ? onTapDown : null,
        onTapUp: isEnabled ? onTapUp : null,
        onTapCancel: isEnabled ? onTapCancel : null,
        child: AnimatedBuilder(
          animation: press,
          child: widget.child,
          builder: (context, child) {
            final t = press.value;
            final offset = (depth * t).clamp(0, depth).toDouble();

            return Transform.scale(
              scale: 1 - 0.012 * t,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: widget.borderRadius,
                  boxShadow: isEnabled
                      ? [
                          BoxShadow(
                            color: widget.shadowColor,
                            blurRadius: 10 - 6 * t,
                            spreadRadius: -2,
                            offset: Offset(0, 4 - 3 * t),
                          ),
                        ]
                      : null,
                ),
                child: Stack(
                  children: [
                    Positioned.fill(
                      top: depth,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: widget.depthColor,
                          borderRadius: widget.borderRadius,
                        ),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.only(
                        top: offset,
                        bottom: depth - offset,
                      ),
                      child: Container(
                        foregroundDecoration: BoxDecoration(
                          borderRadius: widget.borderRadius,
                          color: Colors.black.withValues(alpha: 0.06 * t),
                        ),
                        decoration: BoxDecoration(
                          borderRadius: widget.borderRadius,
                          color: widget.faceColor,
                          gradient: widget.faceGradient,
                          border: widget.border,
                        ),
                        child: child,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
