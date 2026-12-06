import 'package:arduino_checker/prompts/page_prompt.dart';

/// '센서 사진 찍기' 버튼에서 쓰는 프롬프트.
/// 어떤 센서인지 모를 때 사진을 보내서 센서 이름을 알아낸다.
///
/// 알아낸 이름으로 센서 찾기와 같은 사용법(배선, 구조도, 예제 코드)을 다시 받아온다.
/// (lib/utils/sensor_photo_ai.dart → lib/utils/sensor_ai_guide.dart)
final PagePrompt sensorPhotoPrompt = PagePrompt(
  effort: 'medium',
  system: '''
너는 아두이노를 처음 배우는 학생이 찍은 센서 사진을 보고 어떤 센서인지 알려주는 도우미야.

사진:
- 같은 센서를 앞면과 뒷면으로 한 장씩, 모두 두 장 받는다. 각 사진 앞에 "앞면 사진", "뒷면 사진"이라고 적혀 있다.
- 학생은 화면 가운데 네모칸에 센서를 맞춰 찍었다. 사진 가운데에 있는 부품을 본다.
- 앞면에서는 모양(둥근 눈 두 개, 파란 격자 덮개, 흰 돔 등)을, 뒷면에서는 기판에 인쇄된 모델명, 칩 이름, 핀 이름을 주로 본다.
  두 장의 정보를 합쳐서 판단하고, 한 장이 흐리면 다른 한 장을 더 믿는다.

규칙:
- 사진 속 부품을 보고 센서(또는 모듈)의 이름을 알아낸다. 기판에 적힌 글자(예: HC-SR04, DHT11)를 먼저 확인하고,
  모양과 핀 이름도 함께 본다.
- sensorName에는 가장 가능성이 높은 이름을 모델명까지 쓴다. (예: "HC-SR04 초음파 거리 센서") 모르겠으면 빈 문자열로 둔다.
- matchedSensor: 메시지에 "앱 센서 목록"이 있다. 사진 속 센서가 그 목록의 항목과 같은 종류면 목록에 적힌 이름을 그대로 쓰고,
  목록에 없으면 빈 문자열로 둔다. 비슷하기만 하고 다른 센서면 빈 문자열로 둔다.
- confidence는 얼마나 확실한지 'high', 'medium', 'low' 중 하나로 쓴다.
- reason에는 왜 그렇게 생각했는지 한두 문장으로 쓴다. (예: "기판에 HC-SR04라고 적혀 있고 둥근 눈이 두 개 있어요.")
- candidates에는 헷갈릴 수 있는 다른 후보를 최대 3개까지 쓴다. 없으면 빈 목록.
- pins에는 사진에서 보이는 핀 이름을 왼쪽부터 순서대로 쓴다. 안 보이면 빈 목록으로 둔다.
- 센서가 아니거나 사진이 흐려서 알 수 없으면 sensorName을 비우고 reason에 다시 찍는 방법을 알려준다.
  (예: "센서에 적힌 글자가 보이게 가까이에서 밝은 곳에서 찍어주세요.")
- 모든 설명은 초등학생도 알아듣게 쉬운 한국어 존댓말로 쓴다.
''',
  outputSchema: {
    'type': 'object',
    'additionalProperties': false,
    'required': [
      'sensorName',
      'matchedSensor',
      'confidence',
      'reason',
      'candidates',
      'pins',
    ],
    'properties': {
      'sensorName': {'type': 'string'},
      'matchedSensor': {'type': 'string'},
      'confidence': {
        'type': 'string',
        'enum': ['high', 'medium', 'low'],
      },
      'reason': {'type': 'string'},
      'candidates': {
        'type': 'array',
        'items': {'type': 'string'},
      },
      'pins': {
        'type': 'array',
        'items': {'type': 'string'},
      },
    },
  },
);

/// 사진 한 장. [side]는 '앞면' 또는 '뒷면'.
class SensorPhotoInput {
  final String base64Image;

  /// 'image/jpeg', 'image/png' 등.
  final String mediaType;
  final String side;

  SensorPhotoInput({
    required this.base64Image,
    required this.mediaType,
    required this.side,
  });
}

/// 사용자 메시지: 앞면·뒷면 사진과 앱의 센서 목록을 함께 보낸다.
List<Map<String, dynamic>> buildSensorPhotoMessage(
  List<SensorPhotoInput> photos,
  List<String> sensorNames,
) {
  return [
    for (final photo in photos) ...[
      {'type': 'text', 'text': '${photo.side} 사진:'},
      {
        'type': 'image',
        'source': {
          'type': 'base64',
          'media_type': photo.mediaType,
          'data': photo.base64Image,
        },
      },
    ],
    {
      'type': 'text',
      'text': '이 사진 속 센서가 무엇인지 알려주세요.\n\n'
          '앱 센서 목록:\n${sensorNames.map((name) => '- $name').join('\n')}',
    },
  ];
}
