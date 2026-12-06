import 'dart:convert';

import 'package:arduino_checker/models/arduino_sensor.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// 센서 설명 페이지의 글을 앱에서 직접 읽어오는 도우미.
///
/// docs.arduino.cc 페이지는 자바스크립트로 그려져서, 주소를 그대로 읽으면
/// (Claude의 웹 읽기 도구로 읽어도) 내용이 없는 빈 페이지만 나온다.
/// 그래서 공식 문서는 같은 내용의 원본 마크다운(GitHub)을 읽는다.
class PageReader {
  /// Claude에게 보낼 글의 최대 길이. 너무 긴 문서는 앞부분만 보낸다.
  static const int maxLength = 60000;

  /// [urls]를 차례로 읽어서 처음 읽힌 문서 글을 돌려준다. 모두 못 읽으면 null.
  static Future<String?> read(List<String> urls) async {
    for (final url in urls) {
      final text = await _get(url);
      if (text != null && text.trim().length > 200) {
        return text.length > maxLength ? text.substring(0, maxLength) : text;
      }
    }
    return null;
  }

  /// 읽어볼 주소들을 좋은 순서대로 돌려준다. Claude에게 링크를 넘길 때도 쓴다.
  static Future<List<String>> candidateUrls(SensorRequest request) async {
    final urls = <String>[];
    if (request.sensor != null) {
      urls.add(request.sensor!.sourceUrl);
    } else {
      // 사용자가 docs.arduino.cc 링크를 붙였으면 원본 마크다운 주소를 찾아본다.
      final sourceUrl = await _docsSourceUrl(request.url);
      if (sourceUrl != null) urls.add(sourceUrl);
    }
    // 사진으로 찾은 센서처럼 링크가 없을 수도 있다.
    if (request.url.isNotEmpty) urls.add(request.url);
    return urls;
  }

  /// docs.arduino.cc 페이지의 page-data.json에서 원본 파일 경로를 찾는다.
  /// (Flutter 웹에서는 브라우저 보안 때문에 실패할 수 있다. 그때는 null)
  static Future<String?> _docsSourceUrl(String link) async {
    final uri = Uri.tryParse(link);
    if (uri == null || uri.host != 'docs.arduino.cc') return null;

    var path = uri.path;
    if (!path.endsWith('/')) path = '$path/';
    final body = await _get('https://docs.arduino.cc/page-data${path}page-data.json');
    if (body == null) return null;

    final match = RegExp(r'"sourcePath":"([^"]+)"').firstMatch(body);
    if (match == null) return null;
    return docsSourceUrl(match.group(1)!);
  }

  static Future<String?> _get(String url) async {
    try {
      final response =
          await http.get(Uri.parse(url)).timeout(Duration(seconds: 15));
      if (response.statusCode != 200) return null;

      final text = utf8.decode(response.bodyBytes, allowMalformed: true);
      final contentType = response.headers['content-type'] ?? '';
      return contentType.contains('html') ? _htmlToText(text) : text;
    } catch (e) {
      debugPrint('페이지 읽기 실패 ($url): $e');
      return null;
    }
  }

  /// HTML에서 태그를 빼고 글만 남긴다.
  static String _htmlToText(String html) {
    return html
        .replaceAll(
          RegExp(r'<(script|style)[^>]*>[\s\S]*?</\1>', caseSensitive: false),
          ' ',
        )
        .replaceAll(RegExp(r'<[^>]+>'), ' ')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&amp;', '&')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
