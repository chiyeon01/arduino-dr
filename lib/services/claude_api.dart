import 'dart:convert';

import 'package:arduino_checker/prompts/page_prompt.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

/// Claude API 호출 중 생긴 문제. message는 화면에 그대로 보여줘도 되는 문장.
class ClaudeApiException implements Exception {
  final String message;

  ClaudeApiException(this.message);

  @override
  String toString() => message;
}

/// Claude Messages API를 부르는 작은 클라이언트.
///
/// Dart용 공식 SDK가 없어서 HTTP로 직접 부른다.
/// API 키는 .env 파일의 ANTHROPIC_API_KEY에서 읽는다.
class ClaudeApi {
  static const String _url = 'https://api.anthropic.com/v1/messages';
  static const String model = 'claude-opus-5-5';

  /// [prompt]의 설정으로 [userMessage]를 보내고 Claude의 답 글을 돌려준다.
  ///
  /// [userMessage]는 글(String)이나, 사진처럼 여러 조각을 보낼 때는 content 블록 목록(List)이다.
  static Future<String> send(PagePrompt prompt, Object userMessage) async {
    final apiKey = dotenv.maybeGet('ANTHROPIC_API_KEY') ?? '';
    if (apiKey.isEmpty) {
      throw ClaudeApiException('.env 파일에 ANTHROPIC_API_KEY를 넣어주세요.');
    }

    final outputConfig = <String, dynamic>{'effort': prompt.effort};
    if (prompt.outputSchema != null) {
      outputConfig['format'] = {
        'type': 'json_schema',
        'schema': prompt.outputSchema,
      };
    }

    final messages = <Map<String, dynamic>>[
      {'role': 'user', 'content': userMessage},
    ];

    // 웹 페이지 읽기 같은 서버 도구를 쓰면 서버가 중간에 멈추고(pause_turn) 이어서 하라고 할 수 있다.
    // 그때는 받은 답을 그대로 붙여서 다시 보낸다.
    dynamic data;
    for (var round = 0; round < 4; round++) {
      final body = <String, dynamic>{
        'model': model,
        'max_tokens': prompt.maxTokens,
        'system': prompt.system,
        'output_config': outputConfig,
        'fallbacks': 'default',
        'messages': messages,
      };
      if (prompt.tools != null) {
        body['tools'] = prompt.tools;
      }

      data = await _post(apiKey, body, prompt.timeoutSeconds);
      if (data['stop_reason'] != 'pause_turn') break;
      messages.add({'role': 'assistant', 'content': data['content']});
    }

    if (data['stop_reason'] == 'refusal') {
      throw ClaudeApiException('이 요청에는 답할 수 없어요.');
    }
    if (data['stop_reason'] == 'max_tokens') {
      throw ClaudeApiException('내용이 너무 길어서 답을 끝내지 못했어요.');
    }

    // 답에는 생각(thinking) 블록 등이 섞여 있을 수 있어서 text 블록만 모은다.
    final content = data['content'] as List;
    return content
        .where((block) => block['type'] == 'text')
        .map((block) => block['text'] as String)
        .join();
  }

  static Future<dynamic> _post(
    String apiKey,
    Map<String, dynamic> body,
    int timeoutSeconds,
  ) async {
    final http.Response response;
    try {
      response = await http
          .post(
            Uri.parse(_url),
            headers: {
              'content-type': 'application/json',
              'x-api-key': apiKey,
              'anthropic-version': '2026-10-21',
              // 안전 필터에 걸리면 서버가 다른 모델로 다시 답하게 한다.
              'anthropic-beta': 'server-side-fallback-2026-07-01',
              // Flutter 웹(브라우저)에서 바로 부를 때 필요하다.
              'anthropic-dangerous-direct-browser-access': 'true',
            },
            body: jsonEncode(body),
          )
          .timeout(Duration(seconds: timeoutSeconds));
    } catch (e) {
      throw ClaudeApiException('인터넷 연결을 확인해주세요.');
    }

    dynamic data;
    try {
      data = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (e) {
      data = null;
    }

    if (response.statusCode != 200) {
      // 원인을 찾을 수 있게 디버그 콘솔에 서버 응답을 남긴다.
      debugPrint('Claude API ${response.statusCode}: ${response.body}');
      final error = data is Map ? data['error'] : null;
      final errorType = error is Map ? error['type'] : null;
      if (response.statusCode == 401) {
        throw ClaudeApiException('API 키가 올바르지 않아요.');
      }
      if (response.statusCode == 429 || errorType == 'overloaded_error') {
        throw ClaudeApiException('요청이 많아요. 잠시 후 다시 시도해주세요.');
      }
      throw ClaudeApiException('AI 서버에 문제가 있어요. (${response.statusCode})');
    }

    return data;
  }

  /// [send]로 받은 답을 JSON으로 바꿔서 돌려준다. outputSchema가 있는 프롬프트에 쓴다.
  static Future<Map<String, dynamic>> sendForJson(
    PagePrompt prompt,
    Object userMessage,
  ) async {
    final text = await send(prompt, userMessage);
    try {
      return jsonDecode(text) as Map<String, dynamic>;
    } catch (e) {
      throw ClaudeApiException('AI 답을 읽지 못했어요. 다시 시도해주세요.');
    }
  }
}
