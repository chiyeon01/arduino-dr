import 'package:arduino_checker/constants/fonts.dart';
import 'package:arduino_checker/constants/colors.dart';
import 'package:arduino_checker/models/arduino_sensor.dart';
import 'package:arduino_checker/utils/sensor_ai_guide.dart';
import 'package:arduino_checker/widgets/wiring_diagram.dart';
import 'package:arduino_checker/widgets/rotating_text.dart';
import 'package:arduino_checker/widgets/loading_indicator_3d.dart';
import 'package:arduino_checker/widgets/link_text.dart';
import 'package:arduino_checker/widgets/app_background.dart';
import 'package:arduino_checker/widgets/app_title.dart';
import 'package:arduino_checker/widgets/expandable_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 센서 찾기에서 고른 센서(또는 사진으로 찾은 센서)의 사용법을 Claude에게 물어보고 보여주는 화면.
class SensorUsageScreen extends StatefulWidget {
  final SensorRequest request;

  /// 사용법을 받아오는 함수. 테스트에서는 가짜 함수로 바꿔 끼운다.
  final Future<SensorGuideResult> Function(SensorRequest request) explain;

  /// 사진으로 찾았을 때의 사진과 결과. 센서 찾기로 왔으면 null.
  final Uint8List? photo;
  final SensorPhotoResult? photoResult;

  const SensorUsageScreen({
    super.key,
    required this.request,
    this.explain = SensorAiGuide.explain,
    this.photo,
    this.photoResult,
  });

  @override
  State<SensorUsageScreen> createState() => _SensorUsageScreenState();
}

class _SensorUsageScreenState extends State<SensorUsageScreen> {
  SensorGuideResult? result;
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
      final guide = await widget.explain(widget.request);
      if (!mounted) return;
      setState(() {
        result = guide;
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
        title: AppTitle(subtitle: 'How to Use'),
      ),
      body: AppBackground(
        // AI가 일하는 동안 배경 회로 선이 은은하게 빛난다.
        glowing: isLoading,
        child: Stack(
          children: [
            SafeArea(child: buildBody()),
          ],
        ),
      ),
    );
  }

  Widget buildBody() {
    if (isLoading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LoadingIndicator3D(),
            SizedBox(height: 20),
            RotatingText(
              texts: [
                '${widget.request.name} 사용법 찾는 중...',
                '핀 연결을 정리하고 있어요',
                '예제 코드를 만드는 중',
                '배선 구조도를 그리고 있어요',
                '자주 하는 실수를 모으는 중',
                '보드에 맞는 핀을 고르는 중',
                '잠시만 기다려 주세요',
              ],
              textAlign: TextAlign.center,
              style: appText(fontSize: 14, color: Colors.black54),
            ),
          ],
        ),
      );
    }

    if (errorMessage != null) {
      return Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline_rounded, color: mainColor, size: 40),
              SizedBox(height: 12),
              Text(
                errorMessage!,
                textAlign: TextAlign.center,
                style: appText(fontSize: 14, color: Colors.black87),
              ),
              SizedBox(height: 16),
              TextButton(
                onPressed: load,
                style: TextButton.styleFrom(foregroundColor: mainColor),
                child: Text('다시 시도'),
              ),
            ],
          ),
        ),
      );
    }

    final guide = result!;
    return ListView(
      padding: EdgeInsets.fromLTRB(24, 8, 24, 32),
      children: [
        if (widget.photo != null && widget.photoResult != null) ...[
          _PhotoSourceCard(
            photo: widget.photo!,
            photoResult: widget.photoResult!,
          ),
          SizedBox(height: 20),
        ],
        Text(
          guide.sensorName,
          style: appText(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            color: Colors.black87,
          ),
        ),
        SizedBox(height: 12),
        SummaryCard(
          label: '한눈에 보기',
          text: guide.summary,
          icon: Icons.lightbulb_outline_rounded,
        ),
        if (!guide.usedDocument) ...[
          SizedBox(height: 12),
          Container(
            padding: EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: mainColor.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '링크를 읽지 못해 일반 사용법으로 안내해요.',
              style: appText(fontSize: 13, color: mainColor),
            ),
          ),
        ],
        SizedBox(height: 28),
        _SectionTitle(title: '사용법', description: '바를 누르면 접고 펼 수 있어요'),
        SizedBox(height: 12),
        if (guide.pins.isNotEmpty) ...[
          ExpandableBar(
            label: '구조도',
            title: '배선 구조도',
            caption: '그림을 누르면 확대돼요',
            initiallyExpanded: true,
            child: WiringDiagram(
              board: guide.board,
              sensorName: guide.sensorName,
              pins: guide.pins,
            ),
          ),
          ExpandableBar(
            label: '연결',
            title: '연결 방법 (${guide.pins.length}개)',
            caption: '센서 핀 → 아두이노 핀',
            color: Colors.indigo,
            initiallyExpanded: true,
            onZoom: () => ZoomDetailScreen.open(
              context,
              title: '연결 방법',
              child: Column(
                children: [for (final pin in guide.pins) _PinRow(pin: pin)],
              ),
            ),
            child: Column(
              children: [for (final pin in guide.pins) _PinRow(pin: pin)],
            ),
          ),
        ],
        if (guide.code.isNotEmpty)
          ExpandableBar(
            label: '코드',
            title: '예제 코드 (${'\n'.allMatches(guide.code).length + 1}줄)',
            caption: '복사해서 IDE에 붙여넣기',
            color: Color(0xFF37474F),
            onZoom: () => ZoomDetailScreen.open(
              context,
              title: '예제 코드',
              child: _CodeBox(code: guide.code),
            ),
            child: _CodeBox(code: guide.code),
          ),
        if (guide.tips.isNotEmpty)
          ExpandableBar(
            label: '주의',
            title: '주의할 점 ${guide.tips.length}개',
            caption: '자주 하는 실수',
            color: Colors.orange.shade800,
            initiallyExpanded: true,
            child: Column(
              children: [for (final tip in guide.tips) _TipRow(tip: tip)],
            ),
          ),
        SizedBox(height: 16),
        if (widget.request.url.isNotEmpty) ...[
          SizedBox(height: 12),
          Text('참고한 링크', style: appText(fontSize: 13, color: Colors.black54)),
          SizedBox(height: 6),
          LinkText(url: widget.request.url),
        ],
      ],
    );
  }
}

/// 사진으로 찾은 센서일 때 맨 위에 보여주는 카드.
class _PhotoSourceCard extends StatelessWidget {
  final Uint8List photo;
  final SensorPhotoResult photoResult;

  const _PhotoSourceCard({required this.photo, required this.photoResult});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: mainColor.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: mainColor.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.memory(
              photo,
              width: 64,
              height: 64,
              fit: BoxFit.cover,
            ),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '사진으로 찾은 센서',
                  style: appText(fontSize: 12, color: Colors.black54),
                ),
                SizedBox(height: 2),
                Text(
                  photoResult.sensorName,
                  style: appText(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  photoResult.confidenceText,
                  style: appText(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: mainColor,
                  ),
                ),
              ],
            ),
          ),
        ],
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

class _PinRow extends StatelessWidget {
  final SensorPin pin;

  const _PinRow({required this.pin});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(bottom: 8),
      padding: EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: mainColor.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: mainColor.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                pin.sensorPin,
                style: appText(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Icon(
                  Icons.arrow_forward_rounded,
                  size: 16,
                  color: mainColor,
                ),
              ),
              Expanded(
                child: Text(
                  pin.arduinoPin,
                  style: appText(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: mainColor,
                  ),
                ),
              ),
            ],
          ),
          if (pin.part.isNotEmpty) ...[
            SizedBox(height: 4),
            Text(
              '선 중간에 ${pin.part}를 끼워요.',
              style: appText(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
          ],
          if (pin.description.isNotEmpty) ...[
            SizedBox(height: 4),
            Text(
              pin.description,
              style: appText(fontSize: 13, color: Colors.black54),
            ),
          ],
        ],
      ),
    );
  }
}

class _CodeBox extends StatelessWidget {
  final String code;

  const _CodeBox({required this.code});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: IconButton(
              tooltip: '코드 복사',
              icon: Icon(Icons.copy_rounded, size: 18, color: Colors.white70),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: code));
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text('코드를 복사했어요.')));
              },
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: SelectableText(
              code,
              style: appText(
                fontFamily: 'monospace',
                fontSize: 13,
                height: 1.5,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TipRow extends StatelessWidget {
  final String tip;

  const _TipRow({required this.tip});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(
              Icons.warning_amber_rounded,
              size: 18,
              color: mainColor,
            ),
          ),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              tip,
              style: appText(fontSize: 14, height: 1.5, color: Colors.black87),
            ),
          ),
        ],
      ),
    );
  }
}
