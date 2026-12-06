/// docs.arduino.cc의 원본 글이 있는 GitHub 저장소(arduino/docs-content) 주소를 만든다.
String docsSourceUrl(String sourcePath) =>
    'https://raw.githubusercontent.com/arduino/docs-content/main/content/$sourcePath';

/// 아두이노 공식 문서(docs.arduino.cc)에 있는 센서·모듈 하나.
class ArduinoSensor {
  /// 공식 문서에 나온 이름. (예: Modulino Distance)
  final String name;

  /// 한국어로 부르는 이름. 검색할 때도 쓴다.
  final String koreanName;

  /// 목록에서 묶어 보여줄 분류. (예: 거리·움직임)
  final String category;

  /// 공식 문서 주소. (사람이 보는 페이지)
  final String url;

  /// 공식 문서의 원본 글(마크다운) 파일 경로. docs-content 저장소의 content/ 아래 경로.
  ///
  /// docs.arduino.cc 페이지는 자바스크립트로 그려져서 주소를 그대로 읽으면 빈 페이지가 나온다.
  /// 그래서 같은 내용의 원본 마크다운을 GitHub에서 읽는다.
  final String sourcePath;

  const ArduinoSensor({
    required this.name,
    required this.koreanName,
    required this.category,
    required this.url,
    required this.sourcePath,
  });

  /// 원본 마크다운을 바로 읽을 수 있는 주소.
  String get sourceUrl => docsSourceUrl(sourcePath);

  /// [query]가 이름, 한국어 이름, 분류 중 하나에 들어 있으면 true.
  bool matches(String query) {
    final text = query.trim().toLowerCase();
    if (text.isEmpty) return true;
    return name.toLowerCase().contains(text) ||
        koreanName.toLowerCase().contains(text) ||
        category.toLowerCase().contains(text);
  }
}

/// 센서 찾기 다이얼로그에서 고른 결과.
/// 목록에서 고르면 [sensor]가 있고, 링크를 직접 붙이면 [sensor]는 null이다.
class SensorRequest {
  final String name;
  final String url;
  final ArduinoSensor? sensor;

  const SensorRequest({
    required this.name,
    required this.url,
    this.sensor,
  });
}

/// 센서 사진으로 알아낸 결과.
class SensorPhotoResult {
  /// 알아낸 센서 이름. 모르면 빈 문자열.
  final String sensorName;

  /// 앱 센서 목록에서 같은 센서. 없으면 null.
  final ArduinoSensor? matchedSensor;

  /// 'high', 'medium', 'low'
  final String confidence;
  final String reason;
  final List<String> candidates;
  final List<String> pins;

  const SensorPhotoResult({
    required this.sensorName,
    required this.confidence,
    required this.reason,
    this.matchedSensor,
    this.candidates = const [],
    this.pins = const [],
  });

  bool get isFound => sensorName.isNotEmpty;

  String get confidenceText {
    switch (confidence) {
      case 'high':
        return '확실해요';
      case 'medium':
        return '거의 맞아요';
      default:
        return '확실하지 않아요';
    }
  }
}

/// 센서 연결 표의 한 줄. (센서 핀 → 아두이노 핀)
class SensorPin {
  final String sensorPin;
  final String arduinoPin;
  final String description;

  /// 구조도에 그릴 전선 색. 'red', 'black', 'yellow', 'green', 'blue', 'orange', 'white' 중 하나.
  final String wireColor;

  /// 전선 중간에 끼우는 부품. (예: '10kΩ 저항') 없으면 빈 문자열.
  final String part;

  const SensorPin({
    required this.sensorPin,
    required this.arduinoPin,
    required this.description,
    this.wireColor = 'yellow',
    this.part = '',
  });
}

/// Claude가 알려준 센서 사용법.
class SensorGuideResult {
  final String sensorName;
  final String summary;

  /// 예제 코드가 쓰는 보드 이름. (예: Arduino Uno) 구조도에 쓴다.
  final String board;
  final List<SensorPin> pins;
  final String code;
  final List<String> tips;

  /// 공식 문서 내용을 실제로 읽고 답했는지.
  final bool usedDocument;

  const SensorGuideResult({
    required this.sensorName,
    required this.summary,
    required this.pins,
    required this.code,
    required this.tips,
    this.board = 'Arduino Uno',
    this.usedDocument = true,
  });
}
