import 'dart:typed_data';

/// 보드·빵판을 네모칸에 맞춰 올려놓고 찍은 사진을 확인한 결과.
class PlacementCheckResult {
  final bool ok;
  final bool boardVisible;
  final bool breadboardVisible;
  final String message;

  const PlacementCheckResult({
    required this.ok,
    required this.message,
    this.boardVisible = true,
    this.breadboardVisible = true,
  });
}

/// 진단에서 찾은 문제 하나.
class DiagnosisProblem {
  final String title;
  final String detail;
  final String fix;

  /// 이 문제가 가장 잘 보이는 사진 이름. (예: 오른쪽 45°) 없으면 빈 문자열.
  final String photo;

  /// 'high', 'medium', 'low'
  final String severity;

  /// 사진에서 확실히 보이면 true, 추측이면 false.
  final bool certain;

  const DiagnosisProblem({
    required this.title,
    required this.detail,
    required this.fix,
    this.photo = '',
    this.severity = 'high',
    this.certain = true,
  });

  String get severityText {
    switch (severity) {
      case 'high':
        return '꼭 고쳐야 해요';
      case 'medium':
        return '문제가 될 수 있어요';
      default:
        return '고치면 좋아요';
    }
  }
}

/// 사진에서 알아낸 전선 연결 하나.
class WireConnection {
  final String from;
  final String to;
  final String color;

  const WireConnection({
    required this.from,
    required this.to,
    required this.color,
  });
}

/// 온디바이스 전선 분할 모델이 사진 한 장에서 전선만 오려낸 그림.
class WireOverlay {
  final String direction;
  final Uint8List imageBytes;
  final int wireCount;

  const WireOverlay({
    required this.direction,
    required this.imageBytes,
    required this.wireCount,
  });
}

/// 코드대로라면 맞는 연결 하나. "맞는 구조도"를 그릴 때 쓴다.
class CorrectWire {
  /// 부품 이름. (예: LED, 버튼)
  final String part;

  /// 부품 쪽 다리. (예: + 긴 다리)
  final String partPin;

  /// 보드 핀. (예: D13, 5V, GND)
  final String arduinoPin;

  /// 구조도에 그릴 전선 색. red, black, yellow, green, blue, orange, white 중 하나.
  final String wireColor;

  /// 전선 중간에 끼우는 부품. (예: 220Ω 저항) 없으면 빈 문자열.
  final String inlinePart;

  /// 이 연결이 하는 일.
  final String description;

  const CorrectWire({
    required this.part,
    required this.partPin,
    required this.arduinoPin,
    this.wireColor = 'yellow',
    this.inlinePart = '',
    this.description = '',
  });
}

/// 코드와 사진 5장으로 진단한 결과.
class DiagnosisResult {
  final String summary;
  final List<DiagnosisProblem> problems;
  final List<WireConnection> wiring;
  final List<String> checks;
  final String photoIssues;

  /// 전선 분할 모델 결과. 모델이 없으면 빈 목록.
  final List<WireOverlay> wireOverlays;

  /// 코드대로라면 맞는 배선. 없으면 빈 목록.
  final List<CorrectWire> correctWiring;

  const DiagnosisResult({
    required this.summary,
    this.problems = const [],
    this.wiring = const [],
    this.checks = const [],
    this.photoIssues = '',
    this.wireOverlays = const [],
    this.correctWiring = const [],
  });
}
