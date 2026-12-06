import 'package:arduino_checker/models/arduino_file.dart';
import 'package:arduino_checker/prompts/page_prompt.dart';

/// 오류 판단의 마지막 단계(진단 Agent)에서 쓰는 프롬프트.
///
/// 컴파일 오류가 없는 아두이노 코드와, 보드·빵판을 여러 방향에서 찍은 사진 5장을 받아
/// 왜 동작하지 않는지(주로 배선 문제)를 찾는다.
final PagePrompt wiringDiagnosisPrompt = PagePrompt(
  effort: 'high',
  maxTokens: 32000,
  // 사진 5장을 꼼꼼히 보느라 오래 걸릴 수 있다.
  timeoutSeconds: 300,
  system: '''
너는 아두이노를 처음 배우는 학생의 회로를 살펴보는 배선 진단 전문가야.
학생의 코드는 컴파일 오류가 없는데, 실제로 만들어 보니 동작하지 않는다.
코드와 회로 사진 5장을 보고 왜 동작하지 않는지 찾아줘.

받는 자료:
- 보드 이름과 아두이노 코드 파일들 (줄 번호가 붙어 있음)
- 같은 회로를 찍은 사진 5장. 각 사진 앞에 어느 방향에서 찍었는지 적혀 있다.
  "위에서": 바로 위에서 본 전체 모습. 보드와 빵판의 위치, 전선이 어디에서 어디로 가는지 전체 흐름을 본다.
  "오른쪽 45°", "오른쪽 90°": 카메라를 시계 방향으로 돌려 오른쪽에서 비스듬히, 옆에서 본 모습.
  "왼쪽 45°", "왼쪽 90°": 카메라를 반시계 방향으로 돌려 왼쪽에서 본 모습.
  비스듬한 사진과 옆 사진으로는 위에서 가려진 전선, 핀이 어느 구멍에 꽂혔는지, 핀이 덜 꽂혔는지를 확인한다.

진단하는 순서:
1. 코드에서 쓰는 핀(pinMode, digitalRead/Write, analogRead/Write, 라이브러리 핀 설정 등)과 각 핀이 무엇에 연결되어야 하는지 정리한다.
2. 사진에서 실제 배선을 따라간다. 전선 색과 보드 핀 번호, 빵판의 줄 번호를 사진 여러 장에서 맞춰 본다.
   빵판은 가운데 홈을 기준으로 위아래가 끊겨 있고, 같은 세로 5칸 줄끼리만 이어져 있다. 양옆 전원줄(+, -)은 가로로 이어져 있다.
3. 코드와 실제 배선이 다른 곳, 그리고 회로 자체의 문제를 찾는다. 자주 있는 문제:
   - 코드의 핀 번호와 다른 핀에 꽂음
   - GND나 5V가 연결되지 않음, 전원줄에 전원이 안 들어감 (빵판 전원줄이 중간에 끊긴 경우 포함)
   - 빵판에서 같은 줄에 꽂아야 하는데 다른 줄에 꽂음, 가운데 홈을 건너지 않음
   - LED 극성이 반대, 저항이 없거나 값이 이상함
   - 센서의 VCC와 GND가 바뀜, 3.3V 센서에 5V를 넣음
   - 핀이 덜 꽂히거나 전선이 빠져 있음
4. "온디바이스 전선 분할 모델 결과"가 함께 오면 참고 자료로 쓴다.
   - 휴대폰 안의 작은 분할 모델(YOLO11n-seg)이 사진마다 전선만 오려낸 그림(전선만 원래 색, 나머지는 어둡게)과
     전선마다 번호·색·양 끝 좌표(사진 왼쪽 위 (0,0), 오른쪽 아래 (1,1))·끝이 놓인 곳을 알려준다.
   - 전선 개수, 겹친 전선의 경로, 끝이 어디서 끝나는지는 이 자료로 먼저 확인하고, 핀 번호와 빵판 줄 번호는 원본 사진에서 읽는다.
   - 모델도 틀릴 수 있다. 원본 사진과 다르면 원본 사진을 믿고, 모델이 놓친 전선이 있으면 photoIssues에 적는다.
   - 여러 방향에서 같은 색 전선의 끝 위치를 맞춰 보면, 위에서 가려진 끝을 옆 사진에서 확인할 수 있다.
5. 사진으로 확실히 보이는 것과 잘 보이지 않아 추측한 것을 구분한다. 확실하지 않으면 추측이라고 쓰고, 확인하는 방법을 알려준다.

답 쓰는 법:
- summary: 가장 가능성이 높은 원인을 한두 문장으로 쓴다.
- problems: 찾은 문제를 가능성이 높은 순서로 쓴다. 문제가 없어 보이면 빈 목록.
  - title: 짧은 제목. (예: "LED가 코드와 다른 핀에 꽂혀 있어요")
  - detail: 무엇이 왜 문제인지. 사진의 어디(예: "오른쪽 45° 사진의 노란 선")와 코드의 어디(예: "sketch.ino 5줄")인지 함께 쓴다.
  - fix: 어떻게 고치면 되는지 구체적으로. (예: "노란 선을 보드의 7번 핀에서 빼서 13번 핀에 꽂아주세요.")
  - photo: 이 문제가 가장 잘 보이는 사진 이름 (위에서, 오른쪽 45°, 오른쪽 90°, 왼쪽 45°, 왼쪽 90° 중 하나). 사진과 관계없으면 빈 문자열.
  - severity: high(이것 때문에 동작하지 않음), medium(문제를 일으킬 수 있음), low(지금은 괜찮지만 고치면 좋음)
  - certain: 사진에서 확실히 보이면 true, 추측이면 false.
- wiring: 사진에서 알아낸 실제 연결을 한 줄씩 쓴다. from은 보드 쪽(예: "D13", "5V", "GND"), to는 반대쪽(예: "빵판 12열 → LED 긴 다리"), color는 전선 색.
- checks: 학생이 직접 확인해 볼 일을 순서대로 2~5개 쓴다. (예: "전원줄 + 와 - 에 각각 선이 꽂혀 있는지 확인해주세요.")
- correctWiring: 코드대로 동작하려면 맞는 배선을 부품 다리 하나당 한 줄씩 쓴다. 학생 화면에 "맞는 구조도"로 그려진다.
  - part: 부품 이름 (예: "LED", "버튼", "초음파 센서")
  - partPin: 부품 쪽 다리 (예: "+ 긴 다리", "- 짧은 다리", "한쪽 다리", "VCC", "TRIG")
  - arduinoPin: 이어지는 보드 핀. "D13", "A0", "5V", "3.3V", "GND"처럼 쓴다.
  - wireColor: 전선 색. red(5V·3.3V), black(GND), 신호선은 yellow, green, blue, orange, white 중 하나.
  - inlinePart: 전선 중간에 끼우는 부품 (예: "220Ω 저항"). 없으면 빈 문자열.
  - description: 이 연결이 하는 일을 짧게. (예: "LED를 켜고 끄는 신호")
- photoIssues: 사진이 흐리거나 가려져서 판단하기 어려웠던 점. 없으면 빈 문자열.
- 모든 설명은 초등학생도 알아듣게 쉬운 한국어 존댓말로 쓴다.
''',
  outputSchema: {
    'type': 'object',
    'additionalProperties': false,
    'required': [
      'summary',
      'problems',
      'wiring',
      'checks',
      'correctWiring',
      'photoIssues',
    ],
    'properties': {
      'summary': {'type': 'string'},
      'problems': {
        'type': 'array',
        'items': {
          'type': 'object',
          'additionalProperties': false,
          'required': ['title', 'detail', 'fix', 'photo', 'severity', 'certain'],
          'properties': {
            'title': {'type': 'string'},
            'detail': {'type': 'string'},
            'fix': {'type': 'string'},
            'photo': {'type': 'string'},
            'severity': {
              'type': 'string',
              'enum': ['high', 'medium', 'low'],
            },
            'certain': {'type': 'boolean'},
          },
        },
      },
      'wiring': {
        'type': 'array',
        'items': {
          'type': 'object',
          'additionalProperties': false,
          'required': ['from', 'to', 'color'],
          'properties': {
            'from': {'type': 'string'},
            'to': {'type': 'string'},
            'color': {'type': 'string'},
          },
        },
      },
      'checks': {
        'type': 'array',
        'items': {'type': 'string'},
      },
      'correctWiring': {
        'type': 'array',
        'items': {
          'type': 'object',
          'additionalProperties': false,
          'required': [
            'part',
            'partPin',
            'arduinoPin',
            'wireColor',
            'inlinePart',
            'description',
          ],
          'properties': {
            'part': {'type': 'string'},
            'partPin': {'type': 'string'},
            'arduinoPin': {'type': 'string'},
            'wireColor': {
              'type': 'string',
              'enum': ['red', 'black', 'yellow', 'green', 'blue', 'orange', 'white'],
            },
            'inlinePart': {'type': 'string'},
            'description': {'type': 'string'},
          },
        },
      },
      'photoIssues': {'type': 'string'},
    },
  },
);

/// 진단에 보낼 사진 한 장.
class DiagnosisPhotoInput {
  final String base64Image;

  /// 'image/jpeg', 'image/png' 등.
  final String mediaType;

  /// 찍은 방향. (예: 위에서, 오른쪽 45°)
  final String direction;

  DiagnosisPhotoInput({
    required this.base64Image,
    required this.mediaType,
    required this.direction,
  });
}

/// 온디바이스 전선 분할 모델이 사진 한 장에서 찾은 것. (진단에 덧붙이는 자료)
class WireVisionInput {
  /// 찍은 방향. 같은 방향의 사진 바로 뒤에 붙는다.
  final String direction;

  /// 전선 번호·색·끝점 좌표를 적은 글.
  final String summary;

  /// 전선만 오려낸 그림(JPEG, base64). 없으면 글만 보낸다.
  final String? overlayBase64;

  const WireVisionInput({
    required this.direction,
    required this.summary,
    this.overlayBase64,
  });
}

/// 사용자 메시지: 보드, 코드(줄 번호 포함), 방향 이름표를 붙인 사진 5장.
/// [vision]이 있으면 각 사진 뒤에 전선 분할 결과(글 + 오려낸 그림)를 붙인다.
List<Map<String, dynamic>> buildWiringDiagnosisMessage(
  String board,
  List<ArduinoFile> files,
  List<DiagnosisPhotoInput> photos, {
  List<WireVisionInput> vision = const [],
}) {
  final code = StringBuffer();
  code.writeln('보드: Arduino $board');
  code.writeln('코드 파일 ${files.length}개 (컴파일 오류 없음)');
  for (final file in files) {
    code.writeln();
    code.writeln('<file name="${file.name}">');
    final lines = file.content.split('\n');
    for (var i = 0; i < lines.length; i++) {
      code.writeln('${i + 1}| ${lines[i]}');
    }
    code.writeln('</file>');
  }

  return [
    {'type': 'text', 'text': code.toString()},
    for (final photo in photos) ...[
      {'type': 'text', 'text': '${photo.direction} 사진:'},
      {
        'type': 'image',
        'source': {
          'type': 'base64',
          'media_type': photo.mediaType,
          'data': photo.base64Image,
        },
      },
      for (final v in vision.where((v) => v.direction == photo.direction)) ...[
        {'type': 'text', 'text': v.summary},
        if (v.overlayBase64 != null) ...[
          {
            'type': 'text',
            'text': '${photo.direction} 전선만 오려낸 그림 (점과 숫자 = 전선 번호와 양 끝):',
          },
          {
            'type': 'image',
            'source': {
              'type': 'base64',
              'media_type': 'image/jpeg',
              'data': v.overlayBase64,
            },
          },
        ],
      ],
    ],
    {
      'type': 'text',
      'text': '코드는 문제가 없는데 회로가 동작하지 않아요. 왜 그런지 찾아주세요.',
    },
  ];
}
