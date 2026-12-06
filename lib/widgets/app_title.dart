import 'package:arduino_checker/constants/colors.dart';
import 'package:arduino_checker/constants/fonts.dart';
import 'package:flutter/material.dart';

/// 모든 화면 앱바에 쓰는 제목.
///
/// 맨 위에는 항상 "Arduino Dr."가 있고, 그 아래에 화면 이름([subtitle])을 작게 쓴다.
/// 홈이 아닌 화면에서는 "Arduino Dr."를 살짝 투명하게 해서 화면 이름이 눈에 띄게 한다.
/// 화면이 바뀔 때 "Arduino Dr."는 제자리에서 이어지듯 움직인다. (Hero)
class AppTitle extends StatelessWidget {
  /// 화면 이름. 없으면 홈 화면처럼 "Arduino Dr."만 크게 보여준다.
  final String? subtitle;

  /// 글자색. 카메라 화면처럼 어두운 배경에서는 흰색을 넣는다.
  final Color? color;

  const AppTitle({super.key, this.subtitle, this.color});

  /// 소제목이 있을 때 앱바 높이.
  static const double toolbarHeight = 68;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? mainColor;
    final isHome = subtitle == null;
    final size = isHome ? 32.0 : 24.0;

    final title = Hero(
      tag: 'app-title',
      // 화면이 넘어가는 동안에도 글자 모양이 그대로 보이게 Material로 감싼다.
      child: Material(
        type: MaterialType.transparency,
        child: Opacity(
          opacity: isHome ? 1 : 0.45,
          // 화면이 넘어가며 크기가 바뀌는 동안 칸보다 커지면 살짝 줄여서 그린다.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Arduino',
                  style: appText(
                    color: color,
                    fontWeight: FontWeight.w700,
                    fontSize: size,
                    height: 1.15,
                  ),
                ),
                Text(
                  ' Dr.',
                  style: appText(
                    color: color,
                    fontWeight: FontWeight.w300,
                    fontSize: size,
                    height: 1.15,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (isHome) return title;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        title,
        SizedBox(height: 2),
        Text(
          subtitle!,
          style: appText(
            color: color,
            fontSize: 13,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
          ),
        ),
      ],
    );
  }
}
