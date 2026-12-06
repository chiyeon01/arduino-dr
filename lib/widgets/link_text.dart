import 'package:arduino_checker/constants/colors.dart';
import 'package:arduino_checker/constants/fonts.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// 링크를 브라우저로 연다. 열었으면 true.
Future<bool> openLinkInBrowser(String url) async {
  final uri = Uri.tryParse(url.trim());
  if (uri == null || !uri.hasScheme) return false;
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

/// 누르면 브라우저로 열리는 링크. 길게 누르면 주소를 복사한다.
class LinkText extends StatelessWidget {
  final String url;

  /// 링크를 여는 함수. 테스트에서는 가짜 함수로 바꿔 끼운다.
  final Future<bool> Function(String url) onOpen;

  const LinkText({
    super.key,
    required this.url,
    this.onOpen = openLinkInBrowser,
  });

  Future<void> open(BuildContext context) async {
    final opened = await onOpen(url);
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('링크를 열 수 없어요. 길게 눌러 복사해 보세요.')),
      );
    }
  }

  void copy(BuildContext context) {
    Clipboard.setData(ClipboardData(text: url));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('링크를 복사했어요.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: mainColor.withValues(alpha: 0.05),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => open(context),
        onLongPress: () => copy(context),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Icon(Icons.link_rounded, size: 18, color: mainColor),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  url,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: appText(fontSize: 13, color: mainColor).copyWith(
                    decoration: TextDecoration.underline,
                    decorationColor: mainColor,
                  ),
                ),
              ),
              SizedBox(width: 8),
              Icon(Icons.open_in_new_rounded, size: 16, color: mainColor),
            ],
          ),
        ),
      ),
    );
  }
}
