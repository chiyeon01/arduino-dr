import 'package:arduino_checker/models/arduino_file.dart';
import 'package:arduino_checker/models/check_result.dart';
import 'package:arduino_checker/prompts/error_check_prompt.dart';
import 'package:arduino_checker/services/claude_api.dart';

/// Claude API로 아두이노 스케치의 컴파일 오류를 찾는 검사기.
class ArduinoAiChecker {
  /// 파일들을 한 번에 보내 검사한다. 실패하면 ClaudeApiException을 던진다.
  static Future<ProjectCheckResult> checkProject(
    List<ArduinoFile> files,
    String board,
  ) async {
    final data = await ClaudeApi.sendForJson(
      errorCheckPrompt,
      buildErrorCheckMessage(board, files),
    );

    final fileErrors = <String, List<SyntaxError>>{
      for (final file in files) file.name: [],
    };
    final projectErrors = <String>[
      for (final message in data['projectErrors'] as List) message as String,
    ];

    for (final error in data['fileErrors'] as List) {
      final fileName = error['fileName'] as String;
      final syntaxError = SyntaxError(
        line: error['line'] as int,
        message: error['message'] as String,
      );

      if (fileErrors.containsKey(fileName)) {
        fileErrors[fileName]!.add(syntaxError);
      } else {
        // 모르는 파일 이름이 오면 전체 오류로 보여준다.
        projectErrors.add('$fileName ${syntaxError.line}줄: ${syntaxError.message}');
      }
    }

    for (final errors in fileErrors.values) {
      errors.sort((a, b) => a.line.compareTo(b.line));
    }

    return ProjectCheckResult(
      fileErrors: fileErrors,
      projectErrors: projectErrors,
      summary: data['summary'] as String,
    );
  }
}
