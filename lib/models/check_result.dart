/// 파일 하나에서 찾은 오류 한 개.
class SyntaxError {
  final int line;
  final String message;

  const SyntaxError({required this.line, required this.message});

  @override
  String toString() => '$line: $message';
}

/// 여러 파일로 된 스케치 전체를 검사한 결과.
class ProjectCheckResult {
  final Map<String, List<SyntaxError>> fileErrors;
  final List<String> projectErrors;

  /// 검사 결과를 사용자에게 보여줄 한두 문장짜리 안내 메시지.
  final String summary;

  const ProjectCheckResult({
    required this.fileErrors,
    required this.projectErrors,
    this.summary = '',
  });

  int get errorCount =>
      projectErrors.length +
      fileErrors.values.fold(0, (sum, errors) => sum + errors.length);

  bool get isValid => errorCount == 0;
}
