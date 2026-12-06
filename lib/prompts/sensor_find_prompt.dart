import 'package:arduino_checker/models/arduino_sensor.dart';
import 'package:arduino_checker/prompts/page_prompt.dart';

/// '센서 찾기' 버튼에서 쓰는 프롬프트.
/// 어떤 센서인지 알고 있을 때, 센서 이름과 공식 문서(또는 사용자가 붙인 링크)의 내용을 보내
/// 사용법, 예제 코드, 구조도에 쓸 배선 정보를 받는다.
final PagePrompt sensorFindPrompt = PagePrompt(
  effort: 'medium',
  // 앱이 문서를 못 읽었을 때만 Claude가 직접 링크를 읽도록 웹 페이지 읽기 도구를 준다.
  tools: [
    {'type': 'web_fetch_20260209', 'name': 'web_fetch', 'max_uses': 3},
  ],
  system: '''
너는 아두이노를 처음 배우는 학생에게 센서 연결법을 알려주는 도우미야.
사용자가 센서 이름과 참고 문서를 보내면, 그 센서를 아두이노에 연결하고 쓰는 방법을 알려줘.

참고 문서 읽기:
- 메시지에 <document> 안에 문서 내용이 있으면 그 내용을 바탕으로 답한다. 이때는 web_fetch를 쓰지 않는다.
- 문서 내용이 없으면 메시지의 "읽을 주소"를 web_fetch로 위에서부터 차례로 읽는다.
- 끝내 문서를 읽지 못했으면 일반적인 지식으로 답하고 usedDocument를 false로 둔다. 문서를 읽었으면 true.
- 참고 문서가 아예 없다고 하면(사진으로 찾은 센서) 일반적인 지식으로 답하고 usedDocument를 true로 둔다.

답 쓰는 법:
- 보드는 문서에 나온 보드를 쓰고, 따로 없으면 Arduino Uno 기준으로 설명한다. board에 그 보드 이름을 쓴다.
- sensorName에는 센서의 정확한 이름을 쓴다.
- summary에는 이 센서가 무엇을 재는지, 어떻게 동작하는지 두세 문장으로 쓴다.
- code에는 바로 업로드할 수 있는 완전한 스케치를 쓴다. 주석은 짧은 한국어로 쓰고, 시리얼 모니터로 값을 확인할 수 있게 한다.
  라이브러리가 필요하면 맨 위 주석에 라이브러리 매니저에서 설치할 이름을 적는다.
- pins는 배선 구조도 그림을 그리는 데 쓴다. 그림은 항상 같은 모양이다:
  왼쪽에 Arduino Uno 보드, 오른쪽에 브레드보드(빵판), 센서는 빵판 가운데에 꽂혀 있다.
  전원(5V, 3.3V)은 보드에서 빵판의 + 전원줄로, GND는 - 전원줄로 가고, 거기서 센서 핀으로 이어진다.
  신호선은 보드 핀에서 센서 핀이 꽂힌 빵판 줄로 바로 간다. 이 배치에 맞게 쓴다.
  - 반드시 code와 똑같은 핀 번호를 써야 한다.
  - 센서 핀 하나당 한 줄을, 센서에 실제로 붙어 있는 순서(왼쪽부터)대로 쓴다.
  - sensorPin은 센서에 적힌 핀 이름(VCC, GND, TRIG, OUT 등)을 짧게 쓴다.
  - arduinoPin은 정해진 이름 중 하나만 쓴다: D0~D13, A0~A5, 5V, 3.3V, GND.
    보드 내장 센서처럼 보드가 Uno가 아니어도 Uno에서 같은 역할을 하는 핀 이름으로 쓴다.
  - description에는 그 선이 하는 일을 짧게 쓴다.
  - wireColor는 5V·3.3V는 red, GND는 black, 신호선은 yellow, green, blue, orange, white 중에서 서로 다르게 고른다.
  - 그 선에 저항 같은 부품을 빵판에 함께 꽂아야 하면 part에 "10kΩ 저항"처럼 쓰고, 없으면 빈 문자열로 둔다.
  - 연결할 선이 없으면(보드 내장 센서 등) 빈 목록으로 둔다.
- tips에는 배선할 때 자주 하는 실수나 주의할 점을 2~4개 쓴다. (전압 5V/3.3V, 저항 필요 여부, 극성 등)
- 모든 설명은 초등학생도 알아듣게 쉬운 한국어 존댓말로 쓴다.
- 센서가 아니거나 무엇인지 알 수 없으면 summary에 그렇게 쓰고 pins, tips는 빈 목록, code는 빈 문자열로 둔다.
''',
  outputSchema: {
    'type': 'object',
    'additionalProperties': false,
    'required': [
      'sensorName',
      'summary',
      'board',
      'usedDocument',
      'pins',
      'code',
      'tips',
    ],
    'properties': {
      'sensorName': {'type': 'string'},
      'summary': {'type': 'string'},
      'board': {'type': 'string'},
      'usedDocument': {'type': 'boolean'},
      'pins': {
        'type': 'array',
        'items': {
          'type': 'object',
          'additionalProperties': false,
          'required': [
            'sensorPin',
            'arduinoPin',
            'description',
            'wireColor',
            'part',
          ],
          'properties': {
            'sensorPin': {'type': 'string'},
            // 구조도의 보드 그림에 있는 핀 이름만 쓰게 한다.
            'arduinoPin': {
              'type': 'string',
              'enum': [
                for (var i = 0; i <= 13; i++) 'D$i',
                for (var i = 0; i <= 5; i++) 'A$i',
                '5V',
                '3.3V',
                'GND',
              ],
            },
            'description': {'type': 'string'},
            'wireColor': {
              'type': 'string',
              'enum': [
                'red',
                'black',
                'yellow',
                'green',
                'blue',
                'orange',
                'white',
              ],
            },
            'part': {'type': 'string'},
          },
        },
      },
      'code': {'type': 'string'},
      'tips': {
        'type': 'array',
        'items': {'type': 'string'},
      },
    },
  },
);

/// 사용자 메시지: 센서 이름, 앱이 읽어온 문서 내용, 직접 읽을 주소를 보낸다.
/// [documentText]가 null이면 앱이 문서를 읽지 못한 것이라 Claude가 [readUrls]를 읽게 한다.
String buildSensorFindMessage(
  SensorRequest request,
  String? documentText,
  List<String> readUrls,
) {
  final buffer = StringBuffer();
  buffer.writeln('센서: ${request.name}');
  if (request.sensor != null) {
    buffer.writeln('한국어 이름: ${request.sensor!.koreanName}');
    buffer.writeln('아두이노 공식 문서: ${request.url}');
  } else if (request.url.isNotEmpty) {
    buffer.writeln('사용자가 붙인 링크: ${request.url}');
  }

  if (documentText == null && readUrls.isEmpty) {
    // 사진으로 찾았는데 앱 목록에 없는 센서: 참고 문서 없이 답한다.
    buffer.writeln();
    buffer.writeln('사진으로 알아낸 센서라 참고 문서가 없어요. 일반적인 사용법으로 알려주세요.');
  } else if (documentText != null) {
    buffer.writeln();
    buffer.writeln('<document source="${request.url}">');
    buffer.writeln(documentText);
    buffer.writeln('</document>');
  } else {
    buffer.writeln();
    buffer.writeln('앱에서 문서를 읽지 못했어요. 아래 주소를 차례로 읽어주세요.');
    for (final url in readUrls) {
      buffer.writeln('읽을 주소: $url');
    }
  }

  return buffer.toString();
}
