import 'package:arduino_checker/models/arduino_sensor.dart';
import 'package:arduino_checker/prompts/sensor_find_prompt.dart';
import 'package:arduino_checker/services/claude_api.dart';
import 'package:arduino_checker/services/page_reader.dart';

/// Claude API로 센서 사용법(배선, 예제 코드, 주의할 점)을 받아오는 도우미.
class SensorAiGuide {
  /// 실패하면 ClaudeApiException을 던진다.
  static Future<SensorGuideResult> explain(SensorRequest request) async {
    // 앱이 먼저 문서를 읽어서 보낸다. 못 읽으면 Claude가 링크를 직접 읽는다.
    final readUrls = await PageReader.candidateUrls(request);
    final documentText = await PageReader.read(readUrls);

    final data = await ClaudeApi.sendForJson(
      sensorFindPrompt,
      buildSensorFindMessage(request, documentText, readUrls),
    );

    // 답에 칸이 빠져 있어도 화면이 깨지지 않게 기본값을 넣는다.
    String text(dynamic value, [String fallback = '']) =>
        value is String ? value : fallback;
    List list(dynamic value) => value is List ? value : [];

    return SensorGuideResult(
      sensorName: text(data['sensorName'], request.name),
      summary: text(data['summary']),
      board: text(data['board'], 'Arduino Uno'),
      usedDocument: data['usedDocument'] != false,
      pins: [
        for (final pin in list(data['pins']))
          if (pin is Map)
            SensorPin(
              sensorPin: text(pin['sensorPin'], '?'),
              arduinoPin: text(pin['arduinoPin'], '?'),
              description: text(pin['description']),
              wireColor: text(pin['wireColor'], 'yellow'),
              part: text(pin['part']),
            ),
      ],
      code: text(data['code']),
      tips: [for (final tip in list(data['tips'])) if (tip is String) tip],
    );
  }
}
