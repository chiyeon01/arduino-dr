import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// 앱 전체에서 쓰는 글꼴. 구글 폰트의 Noto Sans KR을 쓴다.
///
/// 구글 폰트는 굵기마다 따로 글꼴을 불러오기 때문에,
/// 화면에서는 `TextStyle(...)` 대신 [appText]를 써야 굵은 글씨도 제대로 보인다.
class AppFonts {
  /// false면 구글 폰트를 쓰지 않고 기본 글꼴로 그린다.
  /// 인터넷이 없는 테스트에서 끈다.
  static bool enabled = true;

  /// 앱에서 쓰는 굵기들. 앱을 켤 때 미리 받아둔다.
  static const weights = [
    FontWeight.w300,
    FontWeight.w400,
    FontWeight.w500,
    FontWeight.w600,
    FontWeight.w700,
    FontWeight.w800,
  ];

  /// [style]에 구글 폰트를 입힌다. 글꼴을 따로 정한 스타일(예: monospace)은 그대로 둔다.
  static TextStyle apply(TextStyle style) {
    if (!enabled || style.fontFamily != null) return style;
    return GoogleFonts.notoSansKr(textStyle: style);
  }

  /// ThemeData에 넣을 글자 테마. (AppBar 제목, 버튼, 스낵바 등 기본 글자)
  static TextTheme textTheme(TextTheme base) {
    if (!enabled) return base;
    return GoogleFonts.notoSansKrTextTheme(base);
  }

  /// 앱을 켤 때 글꼴을 미리 받아둔다. 첫 화면에서 글꼴이 바뀌며 깜빡이는 것을 줄인다.
  /// 인터넷이 느리거나 없으면 [timeout] 뒤에 기본 글꼴로 먼저 시작한다.
  static Future<void> preload({Duration timeout = const Duration(seconds: 3)}) async {
    if (!enabled) return;
    try {
      await GoogleFonts.pendingFonts([
        for (final weight in weights) GoogleFonts.notoSansKr(fontWeight: weight),
      ]).timeout(timeout);
    } catch (_) {
      // 받지 못해도 앱은 켠다. 글꼴은 받아지는 대로 바뀐다.
    }
  }
}

/// `TextStyle(...)` 대신 쓰는 글자 스타일. 구글 폰트(Noto Sans KR)가 입혀진다.
TextStyle appText({
  Color? color,
  double? fontSize,
  FontWeight? fontWeight,
  double? letterSpacing,
  double? height,
  String? fontFamily,
}) {
  return AppFonts.apply(TextStyle(
    color: color,
    fontSize: fontSize,
    fontWeight: fontWeight,
    letterSpacing: letterSpacing,
    height: height,
    fontFamily: fontFamily,
  ));
}
