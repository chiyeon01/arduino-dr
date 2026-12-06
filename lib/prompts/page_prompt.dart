/// 화면 하나가 Claude에게 보낼 프롬프트 설정.
///
/// 화면마다 프롬프트 파일을 하나씩 만들고 (예: error_check_prompt.dart),
/// 그 안에서 PagePrompt를 하나 정의해서 쓴다.
/// 새 화면에 Claude를 붙일 때는 이 폴더에 파일을 하나 더 만들면 된다.
class PagePrompt {
  /// Claude의 역할과 규칙을 정하는 시스템 프롬프트.
  final String system;

  /// 생각을 얼마나 깊게 할지. 'low', 'medium', 'high' 중 하나.
  /// 낮을수록 빠르고 저렴하다.
  final String effort;

  /// 답을 JSON으로 받고 싶을 때 쓰는 JSON 스키마. 일반 글로 받으려면 null.
  final Map<String, dynamic>? outputSchema;

  /// 답의 최대 길이(토큰).
  final int maxTokens;

  /// Claude가 쓸 수 있는 서버 도구. (예: 웹 페이지 읽기) 필요 없으면 null.
  final List<Map<String, dynamic>>? tools;

  /// 한 번 요청할 때 기다리는 최대 시간(초). 사진이 많거나 깊게 생각하면 늘린다.
  final int timeoutSeconds;

  const PagePrompt({
    required this.system,
    this.effort = 'medium',
    this.outputSchema,
    this.maxTokens = 16000,
    this.tools,
    this.timeoutSeconds = 120,
  });
}
