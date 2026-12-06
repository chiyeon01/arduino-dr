import 'dart:async';

import 'package:flutter/material.dart';

/// 여러 문구를 [interval]마다 하나씩 바꿔 보여주는 작은 글씨.
/// 바뀔 때 살짝 위로 올라오며 나타난다.
class RotatingText extends StatefulWidget {
  final List<String> texts;
  final TextStyle? style;
  final TextAlign textAlign;
  final Duration interval;

  const RotatingText({
    super.key,
    required this.texts,
    this.style,
    this.textAlign = TextAlign.start,
    this.interval = const Duration(seconds: 3),
  });

  @override
  State<RotatingText> createState() => _RotatingTextState();
}

class _RotatingTextState extends State<RotatingText> {
  int index = 0;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    startTimer();
  }

  @override
  void didUpdateWidget(RotatingText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.interval != widget.interval ||
        oldWidget.texts.length != widget.texts.length) {
      if (index >= widget.texts.length) index = 0;
      startTimer();
    }
  }

  void startTimer() {
    timer?.cancel();
    timer = null;
    if (widget.texts.length < 2) return;
    timer = Timer.periodic(widget.interval, (_) {
      setState(() => index = (index + 1) % widget.texts.length);
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Alignment get alignment => switch (widget.textAlign) {
        TextAlign.center => Alignment.center,
        TextAlign.right || TextAlign.end => Alignment.centerRight,
        _ => Alignment.centerLeft,
      };

  @override
  Widget build(BuildContext context) {
    if (widget.texts.isEmpty) return SizedBox.shrink();
    final text = widget.texts[index % widget.texts.length];

    return AnimatedSwitcher(
      duration: Duration(milliseconds: 450),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      layoutBuilder: (current, previous) => Stack(
        alignment: alignment,
        children: [...previous, ?current],
      ),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween(begin: Offset(0, 0.25), end: Offset.zero)
              .animate(animation),
          child: child,
        ),
      ),
      child: Text(
        text,
        key: ValueKey(index),
        style: widget.style,
        textAlign: widget.textAlign,
      ),
    );
  }
}
