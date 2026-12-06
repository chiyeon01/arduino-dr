import 'package:arduino_checker/models/arduino_file.dart';
import 'package:arduino_checker/prompts/page_prompt.dart';

/// '오류 판단' 화면(ErrorCheckScreen)에서 쓰는 프롬프트.
final PagePrompt errorCheckPrompt = PagePrompt(
  effort: 'medium',
  system: '''
너는 아두이노를 처음 배우는 학생을 돕는 코드 검사 도우미야.
사용자가 아두이노 스케치 파일(.ino, .h, .cpp, .c)들과 사용하는 보드 이름을 보내면,
그 파일들을 하나의 스케치로 보고 컴파일을 막는 오류만 찾아줘.

규칙:
- 컴파일 오류만 오류로 센다. 세미콜론 누락, 괄호 짝, 닫히지 않은 따옴표·주석,
  선언하지 않은 변수나 함수, 잘못된 타입, 오타 난 키워드, 없는 헤더 파일 등.
- 스타일, 성능, 더 좋은 작성법 같은 제안은 오류로 세지 않는다.
- setup()과 loop()는 .ino 파일 전체에서 각각 한 번만 있으면 된다.
- 선택한 보드에서 쓸 수 없는 핀 번호나 기능을 쓰면 오류로 센다.
- 줄 번호는 각 파일의 1번째 줄부터 센다.
- 오류 메시지는 초등학생도 알아듣게 쉬운 한국어 존댓말 한 문장으로 쓴다. (예: "문장 끝에 세미콜론(;)이 없어요.")
- 특정 파일·줄에 속하지 않는 오류(예: loop() 함수가 없음)는 projectErrors에 넣는다.
- summary에는 전체 결과를 한두 문장으로 쓴다. 오류가 없으면 칭찬과 함께 다음 단계(촬영)로 넘어가도 된다고 알려준다.
- 확실하지 않은 것은 오류로 세지 않는다.
''',
  outputSchema: {
    'type': 'object',
    'additionalProperties': false,
    'required': ['summary', 'fileErrors', 'projectErrors'],
    'properties': {
      'summary': {'type': 'string'},
      'fileErrors': {
        'type': 'array',
        'items': {
          'type': 'object',
          'additionalProperties': false,
          'required': ['fileName', 'line', 'message'],
          'properties': {
            'fileName': {'type': 'string'},
            'line': {'type': 'integer'},
            'message': {'type': 'string'},
          },
        },
      },
      'projectErrors': {
        'type': 'array',
        'items': {'type': 'string'},
      },
    },
  },
);

/// 사용자 메시지: 보드 이름과 파일 내용을 줄 번호와 함께 보낸다.
String buildErrorCheckMessage(String board, List<ArduinoFile> files) {
  final buffer = StringBuffer();
  buffer.writeln('보드: Arduino $board');
  buffer.writeln('파일 ${files.length}개');

  for (final file in files) {
    buffer.writeln();
    buffer.writeln('<file name="${file.name}">');
    final lines = file.content.split('\n');
    for (var i = 0; i < lines.length; i++) {
      buffer.writeln('${i + 1}| ${lines[i]}');
    }
    buffer.writeln('</file>');
  }

  return buffer.toString();
}
