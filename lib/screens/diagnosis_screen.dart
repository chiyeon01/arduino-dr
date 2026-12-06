import 'package:arduino_checker/constants/fonts.dart';
import 'package:arduino_checker/constants/colors.dart';
import 'package:arduino_checker/debug/sample_wiring.dart';
import 'package:arduino_checker/models/arduino_file.dart';
import 'package:arduino_checker/models/diagnosis_result.dart';
import 'package:arduino_checker/models/picked_photo.dart';
import 'package:arduino_checker/utils/wiring_diagnosis_ai.dart';
import 'package:arduino_checker/widgets/step_indicator.dart';
import 'package:arduino_checker/widgets/rotating_text.dart';
import 'package:arduino_checker/widgets/loading_indicator_3d.dart';
import 'package:arduino_checker/widgets/app_background.dart';
import 'package:arduino_checker/widgets/app_title.dart';
import 'package:arduino_checker/models/arduino_sensor.dart';
import 'package:arduino_checker/widgets/expandable_bar.dart';
import 'package:arduino_checker/widgets/wiring_diagram.dart';
import 'package:flutter/material.dart';

/// 오류 판단의 결과 화면.
/// 코드와 사진 5장을 진단 Agent에게 보내고, 왜 동작하지 않는지 보여준다.
class DiagnosisScreen extends StatefulWidget {
  final String board;
  final List<ArduinoFile> files;
  final List<PickedPhoto> photos;

  /// 샘플 사진으로 테스트할 때의 정답. 진단이 끝나면 결과 아래에 보여준다. 실제 촬영이면 null.
  final SampleWiringCase? sample;

  /// 진단 함수. 테스트에서는 가짜 함수로 바꿔 끼운다.
  final Future<DiagnosisResult> Function(
    String board,
    List<ArduinoFile> files,
    List<PickedPhoto> photos,
  )
  diagnose;

  const DiagnosisScreen({
    super.key,
    required this.board,
    required this.files,
    required this.photos,
    this.sample,
    this.diagnose = WiringDiagnosisAi.diagnose,
  });

  @override
  State<DiagnosisScreen> createState() => _DiagnosisScreenState();
}

class _DiagnosisScreenState extends State<DiagnosisScreen> {
  DiagnosisResult? result;
  String? errorMessage;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      isLoading = true;
      errorMessage = null;
    });
    try {
      final diagnosis = await widget.diagnose(
        widget.board,
        widget.files,
        widget.photos,
      );
      if (!mounted) return;
      setState(() {
        result = diagnosis;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        errorMessage = e.toString();
        isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // 배경 무늬가 앱바 뒤까지 이어지게 한다.
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: true,
        foregroundColor: mainColor,
        toolbarHeight: AppTitle.toolbarHeight,
        title: AppTitle(subtitle: 'Diagnosis'),
      ),
      body: AppBackground(
        // AI가 일하는 동안 배경 회로 선이 은은하게 빛난다.
        glowing: isLoading,
        child: Stack(
          children: [
            SafeArea(
              child: ListView(
                padding: EdgeInsets.fromLTRB(24, 8, 24, 32),
                children: [
                  StepIndicator(currentStep: 2),
                  SizedBox(height: 24),
                  _PhotoStrip(photos: widget.photos),
                  SizedBox(height: 24),
                  ...buildBody(),
                  if (widget.sample != null && !isLoading) ...[
                    SizedBox(height: 24),
                    _SampleAnswerCard(sample: widget.sample!),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> buildBody() {
    if (isLoading) {
      return [
        SizedBox(height: 24),
        Center(child: LoadingIndicator3D()),
        SizedBox(height: 20),
        RotatingText(
          texts: [
            '코드와 사진 ${widget.photos.length}장을 살펴보는 중',
            '전선을 하나씩 따라가고 있어요',
            '핀 번호와 코드를 맞춰보는 중',
            'GND와 5V 연결을 확인하는 중',
            '빵판 줄이 맞는지 보는 중',
            '1~2분 정도 걸려요',
            '거의 다 됐어요, 조금만 기다려 주세요',
          ],
          textAlign: TextAlign.center,
          style: appText(fontSize: 14, height: 1.5, color: Colors.black54),
        ),
      ];
    }

    if (errorMessage != null) {
      return [
        Icon(Icons.error_outline_rounded, color: mainColor, size: 40),
        SizedBox(height: 12),
        Text(
          errorMessage!,
          textAlign: TextAlign.center,
          style: appText(fontSize: 14, color: Colors.black87),
        ),
        SizedBox(height: 8),
        Center(
          child: TextButton(
            onPressed: load,
            style: TextButton.styleFrom(foregroundColor: mainColor),
            child: Text('다시 시도'),
          ),
        ),
      ];
    }

    final diagnosis = result!;
    final correctWiring = diagnosis.correctWiring.isNotEmpty
        ? diagnosis.correctWiring
        : (widget.sample != null ? ledButtonCorrectWiring : <CorrectWire>[]);

    return [
      SummaryCard(label: 'AI 진단 요약', text: diagnosis.summary),
      if (diagnosis.problems.isNotEmpty) ...[
        SizedBox(height: 28),
        _SectionTitle(
          title: '찾은 문제 ${diagnosis.problems.length}개',
          description: '가능성 높은 순 · 바를 누르면 펼쳐져요',
        ),
        SizedBox(height: 12),
        for (var i = 0; i < diagnosis.problems.length; i++)
          _ProblemBar(
            number: i + 1,
            problem: diagnosis.problems[i],
            photo: photoNamed(diagnosis.problems[i].photo),
          ),
      ] else ...[
        SizedBox(height: 20),
        Text(
          '뚜렷한 배선 문제는 없어요. 아래를 하나씩 확인해 보세요.',
          style: appText(fontSize: 14, height: 1.5, color: Colors.black54),
        ),
      ],
      if (diagnosis.checks.isNotEmpty ||
          diagnosis.wireOverlays.isNotEmpty ||
          diagnosis.wiring.isNotEmpty) ...[
        SizedBox(height: 28),
        _SectionTitle(title: '더 알아보기', description: '필요한 것만 눌러서 펼쳐 보세요'),
        SizedBox(height: 12),
      ],
      if (diagnosis.checks.isNotEmpty)
        ExpandableBar(
          label: '확인',
          title: '직접 확인해 보세요 (${diagnosis.checks.length}개)',
          caption: '위에서부터 차례로',
          color: Colors.teal,
          onZoom: () => ZoomDetailScreen.open(
            context,
            title: '직접 확인해 보세요',
            child: _ChecksList(checks: diagnosis.checks),
          ),
          child: _ChecksList(checks: diagnosis.checks),
        ),
      if (diagnosis.wireOverlays.isNotEmpty)
        ExpandableBar(
          label: 'AI 전선',
          title: '온디바이스 AI가 찾은 전선',
          caption: '휴대폰 안의 작은 모델이 전선만 오려낸 그림',
          color: Colors.deepPurple,
          initiallyExpanded: true,
          child: _WireOverlayStrip(overlays: diagnosis.wireOverlays),
        ),
      if (diagnosis.wiring.isNotEmpty)
        ExpandableBar(
          label: '연결',
          title: '사진에서 찾은 연결 (${diagnosis.wiring.length}개)',
          caption: 'AI가 따라간 전선',
          color: Colors.indigo,
          onZoom: () => ZoomDetailScreen.open(
            context,
            title: '사진에서 찾은 연결',
            child: Column(
              children: [for (final wire in diagnosis.wiring) _WireRow(wire: wire)],
            ),
          ),
          child: Column(
            children: [for (final wire in diagnosis.wiring) _WireRow(wire: wire)],
          ),
        ),
      if (diagnosis.photoIssues.isNotEmpty) ...[
        SizedBox(height: 10),
        Text(
          '사진 참고: ${diagnosis.photoIssues}',
          style: appText(fontSize: 13, height: 1.5, color: Colors.black54),
        ),
      ],
      SizedBox(height: 28),
      _CorrectDiagramSection(board: widget.board, wiring: correctWiring),
    ];
  }

  PickedPhoto? photoNamed(String name) {
    for (final photo in widget.photos) {
      if (photo.side == name) return photo;
    }
    return null;
  }
}

/// 샘플 사진(led_button.ino)일 때, AI가 맞는 배선을 주지 않으면 대신 쓰는 정답 배선.
const ledButtonCorrectWiring = [
  CorrectWire(
    part: 'LED',
    partPin: '+ 긴 다리',
    arduinoPin: 'D13',
    wireColor: 'yellow',
    inlinePart: '220Ω 저항',
    description: 'LED를 켜고 끄는 신호',
  ),
  CorrectWire(
    part: 'LED',
    partPin: '- 짧은 다리',
    arduinoPin: 'GND',
    wireColor: 'black',
    description: 'LED 전기가 돌아가는 길',
  ),
  CorrectWire(
    part: '버튼',
    partPin: '한쪽 다리',
    arduinoPin: 'D2',
    wireColor: 'green',
    description: '버튼을 눌렀는지 읽는 신호 (INPUT_PULLUP)',
  ),
  CorrectWire(
    part: '버튼',
    partPin: '대각선 다리',
    arduinoPin: 'GND',
    wireColor: 'blue',
    description: '누르면 D2가 GND와 이어져 LOW가 돼요',
  ),
];

/// "문제 1" 처럼 접혀 있다가 누르면 펼쳐지는 문제 하나.
class _ProblemBar extends StatelessWidget {
  final int number;
  final DiagnosisProblem problem;
  final PickedPhoto? photo;

  const _ProblemBar({
    required this.number,
    required this.problem,
    required this.photo,
  });

  Color get color {
    switch (problem.severity) {
      case 'high':
        return mainColor;
      case 'medium':
        return Colors.orange.shade700;
      default:
        return Colors.blueGrey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final caption =
        problem.certain ? problem.severityText : '${problem.severityText} · 추측';
    return ExpandableBar(
      label: '문제 $number',
      title: problem.title,
      caption: caption,
      color: color,
      // 첫 번째(가장 가능성 높은) 문제만 펼쳐 둔다.
      initiallyExpanded: number == 1,
      onZoom: () => ZoomDetailScreen.open(
        context,
        title: '문제 $number',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              caption,
              style: appText(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
            SizedBox(height: 6),
            Text(
              problem.title,
              style: appText(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Colors.black87,
              ),
            ),
            SizedBox(height: 12),
            _ProblemBody(problem: problem, photo: photo, photoHeight: 260),
          ],
        ),
      ),
      child: _ProblemBody(problem: problem, photo: photo),
    );
  }
}

class _ProblemBody extends StatelessWidget {
  final DiagnosisProblem problem;
  final PickedPhoto? photo;
  final double photoHeight;

  const _ProblemBody({
    required this.problem,
    required this.photo,
    this.photoHeight = 160,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          problem.detail,
          style: appText(fontSize: 14, height: 1.6, color: Colors.black87),
        ),
        if (photo != null) ...[
          SizedBox(height: 10),
          ZoomableImage(
            bytes: photo!.bytes,
            height: photoHeight,
            caption: '${photo!.side} 사진 · 눌러서 확대',
          ),
        ],
        if (problem.fix.isNotEmpty) ...[
          SizedBox(height: 10),
          Container(
            padding: EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.green.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.green.withValues(alpha: 0.3)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.build_circle_outlined, size: 18, color: Colors.green.shade700),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '고치는 법: ${problem.fix}',
                    style: appText(
                      fontSize: 14,
                      height: 1.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ChecksList extends StatelessWidget {
  final List<String> checks;

  const _ChecksList({required this.checks});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < checks.length; i++)
          _CheckRow(number: i + 1, text: checks[i]),
      ],
    );
  }
}

/// 맨 아래의 "맞는 구조도 그리기" 버튼. 누르면 코드대로 맞는 배선을 그림으로 그려준다.
class _CorrectDiagramSection extends StatefulWidget {
  final String board;
  final List<CorrectWire> wiring;

  const _CorrectDiagramSection({required this.board, required this.wiring});

  @override
  State<_CorrectDiagramSection> createState() => _CorrectDiagramSectionState();
}

class _CorrectDiagramSectionState extends State<_CorrectDiagramSection> {
  bool shown = false;
  final diagramKey = GlobalKey();

  void show() {
    setState(() => shown = !shown);
    if (!shown) return;
    // 그림이 생기면 화면을 그쪽으로 내려준다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = diagramKey.currentContext;
      if (target != null) {
        Scrollable.ensureVisible(
          target,
          duration: Duration(milliseconds: 400),
          curve: Curves.easeOutCubic,
          alignment: 0.1,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final boardName = widget.board.toLowerCase().startsWith('arduino')
        ? widget.board
        : 'Arduino ${widget.board}';
    final pins = [
      for (final wire in widget.wiring)
        SensorPin(
          sensorPin: '${wire.part} ${wire.partPin}'.trim(),
          arduinoPin: wire.arduinoPin,
          description: wire.description,
          wireColor: wire.wireColor,
          part: wire.inlinePart,
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 52,
          child: FilledButton.icon(
            onPressed: show,
            style: FilledButton.styleFrom(
              backgroundColor: mainColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            icon: Icon(shown ? Icons.expand_less_rounded : Icons.draw_rounded),
            label: Text(
              shown ? '구조도 접기' : '맞는 구조도 그리기',
              style: appText(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: Duration(milliseconds: 300),
          alignment: Alignment.topCenter,
          child: !shown
              ? SizedBox(width: double.infinity)
              : Padding(
                  key: diagramKey,
                  padding: EdgeInsets.only(top: 16),
                  child: pins.isEmpty
                      ? Text(
                          '이번 진단에서는 맞는 배선 정보를 받지 못했어요. 다시 진단하면 그려 드릴게요.',
                          style: appText(
                            fontSize: 14,
                            height: 1.5,
                            color: Colors.black54,
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _SectionTitle(
                              title: '코드대로라면 이렇게 꽂아요',
                              description: '그림을 누르면 크게 볼 수 있어요',
                            ),
                            SizedBox(height: 12),
                            // 왼쪽부터 오른쪽으로 그려지는 것처럼 보여준다.
                            TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0, end: 1),
                              duration: Duration(milliseconds: 1400),
                              curve: Curves.easeInOutCubic,
                              builder: (context, value, child) => ClipRect(
                                clipper: _RevealClipper(value),
                                child: child,
                              ),
                              child: WiringDiagram(
                                board: boardName,
                                sensorName: '회로',
                                pins: pins,
                              ),
                            ),
                            SizedBox(height: 14),
                            for (final wire in widget.wiring)
                              _CorrectWireRow(wire: wire),
                          ],
                        ),
                ),
        ),
      ],
    );
  }
}

class _RevealClipper extends CustomClipper<Rect> {
  final double progress;

  _RevealClipper(this.progress);

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width * progress, size.height);

  @override
  bool shouldReclip(_RevealClipper oldClipper) =>
      oldClipper.progress != progress;
}

class _CorrectWireRow extends StatelessWidget {
  final CorrectWire wire;

  const _CorrectWireRow({required this.wire});

  @override
  Widget build(BuildContext context) {
    final path = [
      wire.arduinoPin,
      if (wire.inlinePart.isNotEmpty) wire.inlinePart,
      '${wire.part} ${wire.partPin}'.trim(),
    ].join(' → ');
    return Padding(
      padding: EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 10,
            height: 10,
            margin: EdgeInsets.only(top: 5, right: 8),
            decoration: BoxDecoration(
              color: _wireColor(wire.wireColor),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.black26),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  path,
                  style: appText(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                  ),
                ),
                if (wire.description.isNotEmpty)
                  Text(
                    wire.description,
                    style: appText(fontSize: 12, height: 1.4, color: Colors.black54),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static Color _wireColor(String name) {
    switch (name) {
      case 'red':
        return Color(0xFFE53935);
      case 'black':
        return Color(0xFF222222);
      case 'green':
        return Color(0xFF43A047);
      case 'blue':
        return Color(0xFF1E88E5);
      case 'orange':
        return Color(0xFFFB8C00);
      case 'white':
        return Colors.white;
      default:
        return Color(0xFFFDD835);
    }
  }
}

/// 찍은 사진 5장을 가로로 보여준다.
class _PhotoStrip extends StatelessWidget {
  final List<PickedPhoto> photos;

  const _PhotoStrip({required this.photos});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 96,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: photos.length,
        separatorBuilder: (context, index) => SizedBox(width: 10),
        itemBuilder: (context, index) => Column(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.memory(
                photos[index].bytes,
                width: 72,
                height: 72,
                fit: BoxFit.cover,
              ),
            ),
            SizedBox(height: 4),
            Text(
              photos[index].side,
              style: appText(fontSize: 11, color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }
}

/// 전선만 오려낸 그림들을 가로로 보여준다. 누르면 크게 본다.
class _WireOverlayStrip extends StatelessWidget {
  final List<WireOverlay> overlays;

  const _WireOverlayStrip({required this.overlays});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 168,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: overlays.length,
        separatorBuilder: (context, index) => SizedBox(width: 12),
        itemBuilder: (context, index) {
          final overlay = overlays[index];
          return GestureDetector(
            onTap: () => showDialog(
              context: context,
              builder: (context) => Dialog(
                backgroundColor: Colors.black,
                insetPadding: EdgeInsets.all(12),
                child: InteractiveViewer(
                  maxScale: 5,
                  child: Image.memory(overlay.imageBytes),
                ),
              ),
            ),
            child: Column(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(
                    overlay.imageBytes,
                    width: 180,
                    height: 136,
                    fit: BoxFit.cover,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  '${overlay.direction} · 전선 ${overlay.wireCount}개',
                  style: appText(fontSize: 12, color: Colors.black54),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final String description;

  const _SectionTitle({required this.title, required this.description});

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
        Text(description, style: appText(fontSize: 13, color: Colors.black54)),
      ],
    );
  }
}

class _CheckRow extends StatelessWidget {
  final int number;
  final String text;

  const _CheckRow({required this.number, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$number.',
            style: appText(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: mainColor,
            ),
          ),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: appText(fontSize: 14, height: 1.5, color: Colors.black87),
            ),
          ),
        ],
      ),
    );
  }
}

class _WireRow extends StatelessWidget {
  final WireConnection wire;

  const _WireRow({required this.wire});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: mainColor.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              wire.from,
              style: appText(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: mainColor,
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 6),
            child: Icon(
              Icons.arrow_forward_rounded,
              size: 16,
              color: Colors.black38,
            ),
          ),
          Expanded(
            child: Text(
              wire.color.isEmpty ? wire.to : '${wire.to} (${wire.color})',
              style: appText(fontSize: 13, color: Colors.black87),
            ),
          ),
        ],
      ),
    );
  }
}

/// 샘플 사진 테스트일 때 진단 결과와 비교할 정답 카드.
class _SampleAnswerCard extends StatelessWidget {
  final SampleWiringCase sample;

  const _SampleAnswerCard({required this.sample});

  @override
  Widget build(BuildContext context) {
    final color = sample.wrong ? Colors.deepOrange : Colors.green;
    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.fact_check_outlined, color: color, size: 20),
              SizedBox(width: 6),
              Text(
                '샘플 정답 · ${sample.title}',
                style: appText(fontSize: 15, fontWeight: FontWeight.w700, color: color),
              ),
            ],
          ),
          SizedBox(height: 8),
          Text(
            sample.answer,
            style: appText(fontSize: 14, height: 1.5, color: Colors.black87),
          ),
          SizedBox(height: 6),
          Text(
            '(${sample.id}) 위 진단 결과가 이 정답과 맞는지 비교해 보세요.',
            style: appText(fontSize: 12, color: Colors.black45),
          ),
        ],
      ),
    );
  }
}
