import 'package:arduino_checker/prompts/page_prompt.dart';

/// 오류 판단 촬영 첫 단계에서 쓰는 프롬프트.
/// 학생이 화면의 네모칸(아두이노 보드, 빵판)에 맞춰 올려놓고 위에서 찍은 사진이
/// 진단에 쓸 만큼 잘 찍혔는지 확인한다.
final PagePrompt placementCheckPrompt = PagePrompt(
  effort: 'low',
  maxTokens: 4000,
  system: '''
너는 아두이노 배선 사진을 찍는 학생을 돕는 촬영 도우미야.
학생은 카메라 화면에 그려진 네모칸 두 개(아두이노 보드 자리, 빵판 자리)에 맞춰 보드와 빵판을 올려놓고 바로 위에서 사진을 찍었어.
이 사진이 배선 진단의 첫 사진(위에서 본 사진)으로 쓸 만한지 확인해줘.

확인할 것:
- boardVisible: 아두이노 보드가 사진 안에 잘리지 않고 다 보이는지.
- breadboardVisible: 빵판이 사진 안에 잘리지 않고 다 보이는지.
- 사진이 너무 흐리거나 어둡거나, 빛 반사가 심해서 전선을 알아볼 수 없는지.
- 바로 위에서 찍었는지 (너무 비스듬하면 안 된다).

ok:
- 보드와 빵판이 모두 보이고, 전선을 알아볼 수 있을 만큼 선명하면 true.
- 네모칸에 딱 맞지 않아도 둘 다 다 보이고 선명하면 true로 한다. 너무 깐깐하게 보지 않는다.

message:
- ok가 true면 "잘 찍혔어요!"처럼 짧게 칭찬한다.
- ok가 false면 무엇을 어떻게 고치면 되는지 한 문장으로 알려준다. (예: "빵판 오른쪽이 잘렸어요. 카메라를 조금 위로 올려주세요.")
- 쉬운 한국어 존댓말로 쓴다.
''',
  outputSchema: {
    'type': 'object',
    'additionalProperties': false,
    'required': ['ok', 'boardVisible', 'breadboardVisible', 'message'],
    'properties': {
      'ok': {'type': 'boolean'},
      'boardVisible': {'type': 'boolean'},
      'breadboardVisible': {'type': 'boolean'},
      'message': {'type': 'string'},
    },
  },
);

/// 사용자 메시지: 위에서 찍은 사진 한 장.
List<Map<String, dynamic>> buildPlacementCheckMessage(
  String base64Image,
  String mediaType,
) {
  return [
    {
      'type': 'image',
      'source': {
        'type': 'base64',
        'media_type': mediaType,
        'data': base64Image,
      },
    },
    {
      'type': 'text',
      'text': '네모칸에 맞춰 아두이노 보드와 빵판을 올려놓고 위에서 찍었어요. 잘 찍혔나요?',
    },
  ];
}
