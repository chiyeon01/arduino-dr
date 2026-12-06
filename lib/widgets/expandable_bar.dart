import 'dart:typed_data';

import 'package:arduino_checker/constants/colors.dart';
import 'package:arduino_checker/constants/fonts.dart';
import 'package:arduino_checker/widgets/app_title.dart';
import 'package:flutter/material.dart';

/// "문제 1", "문제 2" 처럼 번호가 붙은 접이식 바.
///
/// 닫혀 있을 때는 이름표와 제목 한 줄만 보이고, 누르면 아래로 펼쳐져 내용이 보인다.
/// [onZoom]을 주면 펼친 내용 아래에 "크게 보기" 버튼이 생긴다.
class ExpandableBar extends StatefulWidget {
  /// 바 왼쪽 이름표. (예: 문제 1)
  final String label;

  /// 바에 보이는 제목.
  final String title;

  /// 이름표 옆 작은 설명. (예: 꼭 고쳐야 해요) 없으면 빈 문자열.
  final String caption;

  /// 이름표와 테두리 색. 없으면 메인 색.
  final Color? color;

  /// 처음에 펼쳐 둘지.
  final bool initiallyExpanded;

  /// 펼쳤을 때 보이는 내용.
  final Widget child;

  /// "크게 보기"를 눌렀을 때. null이면 버튼을 숨긴다.
  final VoidCallback? onZoom;

  const ExpandableBar({
    super.key,
    required this.label,
    required this.title,
    required this.child,
    this.caption = '',
    this.color,
    this.initiallyExpanded = false,
    this.onZoom,
  });

  @override
  State<ExpandableBar> createState() => _ExpandableBarState();
}

class _ExpandableBarState extends State<ExpandableBar> {
  late bool expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? mainColor;

    return AnimatedContainer(
      duration: Duration(milliseconds: 220),
      margin: EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: expanded ? color.withValues(alpha: 0.55) : Colors.black12,
          width: expanded ? 1.4 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: expanded ? 0.10 : 0.04),
            blurRadius: expanded ? 16 : 8,
            offset: Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: expanded,
            label: '${widget.label} ${expanded ? '접기' : '펼치기'}',
            child: InkWell(
              onTap: () => setState(() => expanded = !expanded),
              child: Padding(
                padding: EdgeInsets.fromLTRB(14, 14, 10, 14),
                child: Row(
                  children: [
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        widget.label,
                        style: appText(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.title,
                            maxLines: expanded ? 4 : 1,
                            overflow: TextOverflow.ellipsis,
                            style: appText(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: Colors.black87,
                            ),
                          ),
                          if (widget.caption.isNotEmpty) ...[
                            SizedBox(height: 2),
                            Text(
                              widget.caption,
                              style: appText(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: color,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    AnimatedRotation(
                      turns: expanded ? 0.5 : 0,
                      duration: Duration(milliseconds: 220),
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: Colors.black45,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: expanded
                ? Padding(
                    padding: EdgeInsets.fromLTRB(16, 0, 16, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Divider(height: 1, color: Colors.black12),
                        SizedBox(height: 12),
                        widget.child,
                        if (widget.onZoom != null) ...[
                          SizedBox(height: 6),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: widget.onZoom,
                              style: TextButton.styleFrom(
                                foregroundColor: color,
                              ),
                              icon: Icon(Icons.zoom_in_rounded, size: 18),
                              label: Text(
                                '크게 보기',
                                style: appText(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  )
                : SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

/// 결과 하나를 전체 화면으로 크게 보는 화면. 글자를 키우고, 사진은 눌러서 확대한다.
class ZoomDetailScreen extends StatelessWidget {
  final String title;
  final Widget child;

  const ZoomDetailScreen({super.key, required this.title, required this.child});

  static void open(
    BuildContext context, {
    required String title,
    required Widget child,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => ZoomDetailScreen(title: title, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        foregroundColor: Colors.black87,
        centerTitle: true,
        toolbarHeight: AppTitle.toolbarHeight,
        title: Text(
          title,
          style: appText(fontSize: 17, fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: MediaQuery(
          // 글자를 1.3배로 키워서 보여준다.
          data: media.copyWith(
            textScaler: TextScaler.linear(media.textScaler.scale(1) * 1.3),
          ),
          child: ListView(
            padding: EdgeInsets.fromLTRB(24, 12, 24, 32),
            children: [child],
          ),
        ),
      ),
    );
  }
}

/// 누르면 검은 화면에서 두 손가락으로 확대해 볼 수 있는 사진.
class ZoomableImage extends StatelessWidget {
  final Uint8List bytes;
  final double? height;
  final String caption;

  const ZoomableImage({
    super.key,
    required this.bytes,
    this.height,
    this.caption = '',
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: () => showDialog(
            context: context,
            builder: (context) => Dialog(
              backgroundColor: Colors.black,
              insetPadding: EdgeInsets.all(12),
              child: InteractiveViewer(maxScale: 5, child: Image.memory(bytes)),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Stack(
              children: [
                Image.memory(
                  bytes,
                  height: height,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
                Positioned(
                  right: 8,
                  bottom: 8,
                  child: Container(
                    padding: EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.55),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.zoom_in_rounded,
                      size: 16,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (caption.isNotEmpty) ...[
          SizedBox(height: 4),
          Text(caption, style: appText(fontSize: 12, color: Colors.black45)),
        ],
      ],
    );
  }
}

/// 결과 요약 한두 문장을 담은 카드. 누르면 전체 화면으로 크게 본다.
class SummaryCard extends StatelessWidget {
  final String text;

  final String label;
  final IconData icon;

  const SummaryCard({
    super.key,
    required this.label,
    required this.text,
    this.icon = Icons.auto_awesome_rounded,
  });

  @override
  Widget build(BuildContext context) {
    Widget body(double size) => Text(
      text,
      style: appText(
        fontSize: size,
        height: 1.5,
        fontWeight: FontWeight.w700,
        color: Colors.black87,
      ),
    );

    return Semantics(
      button: true,
      label: '$label 크게 보기',
      child: GestureDetector(
        onTap: () =>
            ZoomDetailScreen.open(context, title: label, child: body(18)),
        child: Container(
          padding: EdgeInsets.fromLTRB(16, 14, 16, 10),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                mainColor.withValues(alpha: 0.10),
                mainColor.withValues(alpha: 0.03),
              ],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: mainColor.withValues(alpha: 0.25)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 16, color: mainColor),
                  SizedBox(width: 6),
                  Text(
                    label,
                    style: appText(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: mainColor,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 8),
              body(16),
              Align(
                alignment: Alignment.centerRight,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.zoom_in_rounded,
                      size: 14,
                      color: Colors.black38,
                    ),
                    SizedBox(width: 2),
                    Text(
                      '눌러서 크게 보기',
                      style: appText(fontSize: 11, color: Colors.black38),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
