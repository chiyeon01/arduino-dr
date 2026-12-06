import 'package:arduino_checker/constants/fonts.dart';

import 'dart:convert';

import 'package:arduino_checker/constants/colors.dart';
import 'package:arduino_checker/debug/sample_wiring.dart';
import 'package:arduino_checker/models/arduino_file.dart';
import 'package:arduino_checker/models/check_result.dart';
import 'package:arduino_checker/models/picked_photo.dart';
import 'package:arduino_checker/screens/diagnosis_screen.dart';
import 'package:arduino_checker/screens/wiring_capture_screen.dart';
import 'package:arduino_checker/services/claude_api.dart';
import 'package:arduino_checker/utils/arduino_ai_checker.dart';
import 'package:arduino_checker/widgets/pressable_3d.dart';
import 'package:arduino_checker/widgets/step_indicator.dart';
import 'package:file_picker/file_picker.dart';
import 'package:arduino_checker/widgets/rotating_text.dart';
import 'package:arduino_checker/widgets/app_background.dart';
import 'package:flutter/foundation.dart';
import 'package:arduino_checker/widgets/app_title.dart';
import 'package:flutter/material.dart';

class ErrorCheckScreen extends StatefulWidget {
  final List<ArduinoFile> initialFiles;

  /// 파일 검사 함수. 테스트에서 가짜 검사기로 바꿔 끼울 수 있게 열어둔다.
  final Future<ProjectCheckResult> Function(
    List<ArduinoFile> files,
    String board,
  )
  checkProject;

  const ErrorCheckScreen({
    super.key,
    this.initialFiles = const [],
    this.checkProject = ArduinoAiChecker.checkProject,
  });

  @override
  State<ErrorCheckScreen> createState() => _ErrorCheckScreenState();
}

class _ErrorCheckScreenState extends State<ErrorCheckScreen> {
  final List<String> boards = ['Uno', 'Nano', 'Mega', 'Leonardo'];
  late final List<ArduinoFile> files = [...widget.initialFiles];
  String selectedBoard = 'Uno';
  bool isPicking = false;

  // Claude API 검사 상태
  ProjectCheckResult? checkResult;
  String? checkError;
  bool isChecking = false;
  int checkId = 0;

  @override
  void initState() {
    super.initState();
    if (files.isNotEmpty) runCheck();
  }

  @override
  Widget build(BuildContext context) {
    final result = checkResult;
    final canStart =
        files.isNotEmpty && !isChecking && result != null && result.isValid;

    return Scaffold(
      // 배경 무늬가 앱바 뒤까지 이어지게 한다.
      extendBodyBehindAppBar: true,
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: true,
        foregroundColor: mainColor,
        toolbarHeight: AppTitle.toolbarHeight,
        title: AppTitle(subtitle: 'Error Check'),
      ),
      body: AppBackground(
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: EdgeInsets.fromLTRB(24, 8, 24, 24),
                  children: [
                    StepIndicator(currentStep: 0),
                    SizedBox(height: 28),
                    _SectionTitle(
                      title: '보드 선택',
                      descriptions: ['사용 중인 보드를 골라요'],
                    ),
                    SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: boards.map((board) {
                        final isSelected = board == selectedBoard;

                        return ChoiceChip(
                          label: Text(board),
                          selected: isSelected,
                          showCheckmark: false,
                          selectedColor: mainColor,
                          backgroundColor: Colors.white,
                          side: BorderSide(
                            color: isSelected
                                ? mainColor
                                : mainColor.withValues(alpha: 0.2),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          labelStyle: appText(
                            color: isSelected ? Colors.white : Colors.black87,
                            fontWeight: FontWeight.w600,
                          ),
                          onSelected: (_) {
                            if (board == selectedBoard) return;
                            setState(() {
                              selectedBoard = board;
                            });
                            runCheck();
                          },
                        );
                      }).toList(),
                    ),
                    SizedBox(height: 28),
                    _SectionTitle(
                      title: '스케치 파일',
                      descriptions: [
                        '.ino와 함께 쓰는 .h, .cpp도 넣어요',
                        '여러 파일을 한 번에 고를 수 있어요',
                        '넣으면 AI가 문법부터 확인해요',
                        '오류가 없어야 촬영을 시작해요',
                        '같은 이름 파일은 새 파일로 바뀌어요',
                      ],
                    ),
                    SizedBox(height: 12),
                    _AddFileButton(
                      hasFiles: files.isNotEmpty,
                      isLoading: isPicking,
                      onPressed: pickFiles,
                    ),
                    ...files.map(
                      (file) => Padding(
                        padding: EdgeInsets.only(top: 12),
                        child: _FileCard(
                          file: file,
                          errors: isChecking || result == null
                              ? null
                              : result.fileErrors[file.name] ?? [],
                          onRemove: () {
                            setState(() {
                              files.remove(file);
                            });
                            runCheck();
                          },
                        ),
                      ),
                    ),
                    if (files.isNotEmpty) ...[
                      SizedBox(height: 16),
                      _SyntaxResult(
                        result: result,
                        isChecking: isChecking,
                        errorMessage: checkError,
                        onRetry: runCheck,
                      ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(24, 0, 24, 16),
                child: Pressable3D(
                  onPressed: canStart ? onStartPressed : null,
                  depthColor: canStart
                      ? Color.lerp(mainColor, Colors.black, 0.45)!
                      : Color.lerp(mainColor, Colors.white, 0.7)!,
                  shadowColor: mainColor.withValues(alpha: 0.18),
                  faceColor: canStart
                      ? mainColor
                      : Color.lerp(mainColor, Colors.white, 0.8),
                  child: SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.videocam_outlined, color: Colors.white),
                        SizedBox(width: 8),
                        Text(
                          '촬영하고 진단 시작',
                          style: appText(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool get isMobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> pickFiles() async {
    setState(() {
      isPicking = true;
    });

    try {
      final picked = await FilePicker.pickFiles(
        dialogTitle: '아두이노 파일 선택',
        // Android·iOS는 확장자를 파일 종류(MIME)로 바꿔 거르는데, .ino·.h·.cpp는 종류가 없어서
        // .c 말고는 고를 수 없게 된다. 휴대폰에서는 모든 파일을 보여주고 아래에서 확장자로 거른다.
        type: isMobile ? FileType.any : FileType.custom,
        allowedExtensions: isMobile ? null : ArduinoFile.allowedExtensions,
      );

      final added = <ArduinoFile>[];
      final skipped = <String>[];

      for (final platformFile in picked) {
        final file = ArduinoFile(
          name: platformFile.name,
          content: utf8.decode(
            await platformFile.readAsBytes(),
            allowMalformed: true,
          ),
        );

        if (ArduinoFile.allowedExtensions.contains(file.extension)) {
          added.add(file);
        } else {
          skipped.add(file.name);
        }
      }

      setState(() {
        for (final file in added) {
          // 같은 이름의 파일을 다시 넣으면 새 파일로 바꾼다.
          files.removeWhere((existing) => existing.name == file.name);
          files.add(file);
        }
      });

      if (added.isNotEmpty) runCheck();

      if (skipped.isNotEmpty && mounted) {
        showMessage('아두이노 파일이 아니라 뺐어요: ${skipped.join(', ')}');
      }
    } catch (e) {
      if (mounted) showMessage('파일을 불러오지 못했어요.');
    } finally {
      if (mounted) {
        setState(() {
          isPicking = false;
        });
      }
    }
  }

  /// 지금 파일들을 Claude API로 검사한다.
  /// 검사 중에 파일이나 보드가 바뀌면 이전 결과는 버리고 마지막 검사 결과만 쓴다.
  Future<void> runCheck() async {
    final id = ++checkId;

    if (files.isEmpty) {
      setState(() {
        checkResult = null;
        checkError = null;
        isChecking = false;
      });
      return;
    }

    setState(() {
      isChecking = true;
      checkError = null;
    });

    String? error;
    ProjectCheckResult? result;
    try {
      result = await widget.checkProject([...files], selectedBoard);
    } on ClaudeApiException catch (e) {
      error = e.message;
    } catch (e) {
      error = '검사 실패. 다시 시도해 주세요.';
    }

    if (!mounted || id != checkId) return;
    setState(() {
      checkResult = result;
      checkError = error;
      isChecking = false;
    });
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  /// 촬영 단계로 간다. 사진 5장을 다 찍으면 진단 결과 화면으로 간다.
  Future<void> onStartPressed() async {
    lastSampleWiring = null;
    final photos = await Navigator.push<List<PickedPhoto>>(
      context,
      MaterialPageRoute(builder: (_) => WiringCaptureScreen()),
    );
    if (photos == null || photos.isEmpty || !mounted) return;
    // 샘플 사진을 골랐으면 진단 화면에 정답을 같이 보여준다.
    final sample = lastSampleWiring;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DiagnosisScreen(
          board: selectedBoard,
          files: [...files],
          photos: photos,
          sample: sample,
        ),
      ),
    );
  }
}

class _AddFileButton extends StatelessWidget {
  final bool hasFiles;
  final bool isLoading;
  final VoidCallback onPressed;

  const _AddFileButton({
    required this.hasFiles,
    required this.isLoading,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Pressable3D(
      onPressed: isLoading ? null : onPressed,
      depth: 2,
      depthColor: Color.lerp(mainColor, Colors.white, 0.75)!,
      shadowColor: mainColor.withValues(alpha: 0.06),
      faceColor: Color.lerp(mainColor, Colors.white, 0.96),
      border: Border.all(color: mainColor.withValues(alpha: 0.3)),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(
          horizontal: 20,
          vertical: hasFiles ? 16 : 32,
        ),
        child: hasFiles
            ? Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _leadingIcon(20),
                  SizedBox(width: 8),
                  Text(
                    '파일 추가',
                    style: appText(
                      color: mainColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              )
            : Column(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: mainColor.withValues(alpha: 0.1),
                    ),
                    child: _leadingIcon(28),
                  ),
                  SizedBox(height: 12),
                  Text(
                    '아두이노 파일 선택',
                    style: appText(
                      color: mainColor,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    '.ino  .h  .cpp  .c  ·  여러 개 가능',
                    style: appText(fontSize: 12, color: Colors.black54),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _leadingIcon(double size) {
    if (isLoading) {
      return SizedBox(
        width: size * 0.8,
        height: size * 0.8,
        child: CircularProgressIndicator(strokeWidth: 2.5, color: mainColor),
      );
    }
    return Icon(Icons.upload_file_rounded, color: mainColor, size: size);
  }
}

class _FileCard extends StatelessWidget {
  final ArduinoFile file;

  /// null이면 아직 검사 결과가 없다 (검사 중이거나 실패).
  final List<SyntaxError>? errors;
  final VoidCallback onRemove;

  const _FileCard({
    required this.file,
    required this.errors,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final errors = this.errors ?? [];
    final isChecked = this.errors != null;
    final isValid = errors.isEmpty;
    final statusColor = !isChecked
        ? Colors.black38
        : isValid
        ? Colors.green.shade700
        : mainColor;
    final visibleErrors = errors.take(3).toList();

    return Container(
      padding: EdgeInsets.fromLTRB(16, 12, 8, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isValid
              ? Colors.black.withValues(alpha: 0.08)
              : mainColor.withValues(alpha: 0.35),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Color(0xFF1E1E1E),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  file.extension.toUpperCase(),
                  style: appText(
                    color: file.isSketch ? mainColor : Colors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      file.name,
                      overflow: TextOverflow.ellipsis,
                      style: appText(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Colors.black87,
                      ),
                    ),
                    SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(
                          !isChecked
                              ? Icons.hourglass_top_rounded
                              : isValid
                              ? Icons.check_circle_rounded
                              : Icons.error_rounded,
                          color: statusColor,
                          size: 14,
                        ),
                        SizedBox(width: 4),
                        Text(
                          !isChecked
                              ? '${file.lineCount}줄'
                              : isValid
                              ? '${file.lineCount}줄 · 문법 오류 없음'
                              : '${file.lineCount}줄 · 오류 ${errors.length}개',
                          style: appText(
                            fontSize: 12,
                            color: statusColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: '파일 빼기',
                onPressed: onRemove,
                icon: Icon(Icons.close_rounded, color: Colors.black38),
              ),
            ],
          ),
          if (!isValid) ...[
            SizedBox(height: 8),
            ...visibleErrors.map((error) => _ErrorRow(error: error)),
            if (errors.length > visibleErrors.length)
              Text(
                '외 ${errors.length - visibleErrors.length}개',
                style: appText(fontSize: 12, color: Colors.black54),
              ),
          ],
        ],
      ),
    );
  }
}

class _ErrorRow extends StatelessWidget {
  final SyntaxError error;

  const _ErrorRow({required this.error});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: 6, right: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: mainColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              '${error.line}줄',
              style: appText(
                color: mainColor,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              error.message,
              style: appText(fontSize: 13, height: 1.4, color: Colors.black87),
            ),
          ),
        ],
      ),
    );
  }
}

class _SyntaxResult extends StatelessWidget {
  final ProjectCheckResult? result;
  final bool isChecking;
  final String? errorMessage;
  final VoidCallback onRetry;

  const _SyntaxResult({
    required this.result,
    required this.isChecking,
    required this.errorMessage,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final result = this.result;
    final isValid = result != null && result.isValid;
    final color = isChecking
        ? Colors.black54
        : isValid
        ? Colors.green.shade700
        : mainColor;

    final String title;
    final List<String> messages;
    if (isChecking) {
      title = '코드 확인 중...';
      messages = [];
    } else if (result == null) {
      title = '검사 실패';
      messages = [errorMessage ?? '다시 시도해 주세요.'];
    } else {
      title = isValid ? '문법 오류 없음' : '문법 오류 ${result.errorCount}개';
      messages = result.projectErrors;
    }

    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (isChecking)
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: mainColor,
                  ),
                )
              else
                Icon(
                  isValid ? Icons.check_circle_rounded : Icons.error_rounded,
                  color: color,
                  size: 20,
                ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: appText(
                    color: color,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (!isChecking && result == null)
                TextButton(
                  onPressed: onRetry,
                  child: Text(
                    '다시 검사',
                    style: appText(
                      color: mainColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          // Claude가 보내준 안내 메시지
          if (!isChecking && result != null && result.summary.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                result.summary,
                style: appText(
                  fontSize: 13,
                  height: 1.4,
                  color: Colors.black87,
                ),
              ),
            ),
          ...messages.map(
            (message) => Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                '· $message',
                style: appText(
                  fontSize: 13,
                  height: 1.4,
                  color: Colors.black87,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;

  /// 제목 아래 작은 글씨. 두 개 이상이면 3초마다 돌아가며 보여준다.
  final List<String> descriptions;

  const _SectionTitle({required this.title, required this.descriptions});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: appText(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: Colors.black87,
          ),
        ),
        SizedBox(height: 4),
        RotatingText(
          texts: descriptions,
          style: appText(fontSize: 13, color: Colors.black54),
        ),
      ],
    );
  }
}
