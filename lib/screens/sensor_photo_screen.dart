import 'package:arduino_checker/constants/fonts.dart';
import 'package:arduino_checker/constants/colors.dart';
import 'package:arduino_checker/models/arduino_sensor.dart';
import 'package:arduino_checker/utils/sensor_photo_ai.dart';
import 'package:arduino_checker/widgets/menu_button.dart';
import 'package:arduino_checker/widgets/rotating_text.dart';
import 'package:arduino_checker/widgets/loading_indicator_3d.dart';
import 'package:arduino_checker/widgets/app_background.dart';
import 'package:arduino_checker/widgets/app_title.dart';
import 'package:arduino_checker/widgets/expandable_bar.dart';
import 'package:flutter/material.dart';

import 'sensor_camera_screen.dart';
import 'sensor_usage_screen.dart';

/// 카메라 화면을 열어 센서 앞면과 뒷면을 찍는다. 그만두면 null.
Future<List<PickedPhoto>?> takeSensorPhotos(BuildContext context) {
  return Navigator.push<List<PickedPhoto>>(
    context,
    MaterialPageRoute(builder: (_) => SensorCameraScreen()),
  );
}

/// 센서 사진 찍기 화면.
///
/// 들어오면 바로 카메라 화면이 열려 센서 앞면과 뒷면을 차례로 찍고,
/// 두 장을 Claude에게 보내 어떤 센서인지 알아낸다.
/// 알아내면 '사용법 보기'로 센서 찾기와 같은 결과 화면(SensorUsageScreen)으로 간다.
class SensorPhotoScreen extends StatefulWidget {
  /// 사진을 찍는 함수. 테스트에서는 가짜 함수로 바꿔 끼운다.
  final Future<List<PickedPhoto>?> Function(BuildContext context) takePhotos;

  /// 사진으로 센서를 알아내는 함수. 테스트에서는 가짜 함수로 바꿔 끼운다.
  final Future<SensorPhotoResult> Function(List<PickedPhoto> photos) identify;

  /// 화면에 들어오자마자 카메라를 켤지.
  final bool openCameraOnStart;

  const SensorPhotoScreen({
    super.key,
    this.takePhotos = takeSensorPhotos,
    this.identify = SensorPhotoAi.identify,
    this.openCameraOnStart = true,
  });

  @override
  State<SensorPhotoScreen> createState() => _SensorPhotoScreenState();
}

class _SensorPhotoScreenState extends State<SensorPhotoScreen> {
  List<PickedPhoto> photos = [];
  SensorPhotoResult? result;
  String? errorMessage;
  bool isIdentifying = false;

  @override
  void initState() {
    super.initState();
    if (widget.openCameraOnStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) => takePhotos());
    }
  }

  Future<void> takePhotos() async {
    List<PickedPhoto>? picked;
    try {
      picked = await widget.takePhotos(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => errorMessage = '카메라를 열 수 없어요. 권한을 확인해 주세요.');
      return;
    }
    if (picked == null || picked.isEmpty || !mounted) return;

    setState(() {
      photos = picked!;
      result = null;
      errorMessage = null;
    });
    await identify();
  }

  Future<void> identify() async {
    if (photos.isEmpty) return;

    setState(() {
      isIdentifying = true;
      errorMessage = null;
    });
    try {
      final found = await widget.identify(photos);
      if (!mounted) return;
      setState(() {
        result = found;
        isIdentifying = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        errorMessage = e.toString();
        isIdentifying = false;
      });
    }
  }

  void openUsage() {
    final found = result;
    if (found == null || photos.isEmpty) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SensorUsageScreen(
          request: SensorPhotoAi.toRequest(found),
          photo: photos.first.bytes,
          photoResult: found,
        ),
      ),
    );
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
        title: AppTitle(subtitle: 'Sensor Photo'),
      ),
      body: AppBackground(
        // AI가 일하는 동안 배경 회로 선이 은은하게 빛난다.
        glowing: isIdentifying,
        child: Stack(
          children: [
            SafeArea(
              child: photos.isEmpty ? buildEmpty() : buildWithPhotos(),
            ),
          ],
        ),
      ),
    );
  }

  /// 아직 사진이 없을 때 (카메라를 취소했을 때 등)
  Widget buildEmpty() {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(Icons.photo_camera_outlined, size: 64, color: mainColor),
          SizedBox(height: 16),
          Text(
            '센서를 찍어주세요',
            textAlign: TextAlign.center,
            style: appText(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: Colors.black87,
            ),
          ),
          SizedBox(height: 8),
          RotatingText(
            texts: [
              '앞면과 뒷면을 한 장씩 찍어요',
              '글자(예: HC-SR04)가 보이게 찍어요',
              '핀이 보이면 더 정확해요',
              '밝은 곳에서 찍어주세요',
              '흔들리지 않게 잠깐 멈춰요',
            ],
            textAlign: TextAlign.center,
            style: appText(fontSize: 15, height: 1.5, color: Colors.black54),
          ),
          if (errorMessage != null) ...[
            SizedBox(height: 16),
            Text(
              errorMessage!,
              textAlign: TextAlign.center,
              style: appText(fontSize: 14, color: mainColor),
            ),
          ],
          SizedBox(height: 32),
          MenuButton(
            label: '사진 찍기',
            description: '앞면 → 뒷면',
            icon: Icons.photo_camera_outlined,
            isPrimary: true,
            onPressed: takePhotos,
          ),
        ],
      ),
    );
  }

  Widget buildWithPhotos() {
    return ListView(
      padding: EdgeInsets.fromLTRB(24, 8, 24, 32),
      children: [
        Row(
          children: [
            for (var i = 0; i < photos.length; i++) ...[
              if (i > 0) SizedBox(width: 12),
              Expanded(
                child: Column(
                  children: [
                    // 누르면 크게 확대해서 볼 수 있다.
                    GestureDetector(
                      onTap: () => showDialog(
                        context: context,
                        builder: (context) => Dialog(
                          backgroundColor: Colors.black,
                          insetPadding: EdgeInsets.all(12),
                          child: InteractiveViewer(
                            maxScale: 5,
                            child: Image.memory(photos[i].bytes),
                          ),
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: Image.memory(photos[i].bytes, fit: BoxFit.cover),
                        ),
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      photos[i].side,
                      style: appText(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        SizedBox(height: 20),
        if (isIdentifying)
          Column(
            children: [
              SizedBox(height: 8),
              LoadingIndicator3D(size: 60),
              SizedBox(height: 16),
              RotatingText(
                texts: [
                  '어떤 센서인지 보는 중...',
                  '센서 글자를 읽고 있어요',
                  '핀 모양을 살펴보는 중',
                  '핀 이름(VCC, GND)을 찾는 중',
                  '비슷한 센서와 비교하는 중',
                  '사용법을 준비하고 있어요',
                  '거의 다 됐어요',
                ],
                textAlign: TextAlign.center,
                style: appText(fontSize: 15, color: Colors.black54),
              ),
            ],
          ),
        if (errorMessage != null) ...[
          Text(
            errorMessage!,
            textAlign: TextAlign.center,
            style: appText(fontSize: 14, color: mainColor),
          ),
          SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: identify,
              style: TextButton.styleFrom(foregroundColor: mainColor),
              child: Text('다시 시도'),
            ),
          ),
        ],
        if (result != null) _PhotoResultCard(result: result!),
        SizedBox(height: 24),
        if (result != null && result!.isFound) ...[
          MenuButton(
            label: '사용법 보기',
            description: '배선도와 예제 코드',
            icon: Icons.menu_book_outlined,
            isPrimary: true,
            onPressed: openUsage,
          ),
          SizedBox(height: 16),
        ],
        if (!isIdentifying)
          MenuButton(
            label: '다시 찍기',
            description: '앞면 → 뒷면 다시',
            icon: Icons.refresh_rounded,
            isPrimary: false,
            onPressed: takePhotos,
          ),
      ],
    );
  }
}

/// 사진으로 알아낸 센서를 보여주는 카드.
class _PhotoResultCard extends StatelessWidget {
  final SensorPhotoResult result;

  const _PhotoResultCard({required this.result});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: mainColor.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: mainColor.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            result.isFound ? '사진 속 센서는' : '센서를 알아보지 못했어요',
            style: appText(fontSize: 13, color: Colors.black54),
          ),
          if (result.isFound) ...[
            SizedBox(height: 4),
            Text(
              result.sensorName,
              style: appText(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: Colors.black87,
              ),
            ),
            SizedBox(height: 6),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: mainColor,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                result.confidenceText,
                style: appText(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ],
          SizedBox(height: 12),
          ExpandableBar(
            label: '근거',
            title: result.isFound ? '왜 이 센서라고 봤나요?' : '왜 알아보지 못했나요?',
            initiallyExpanded: true,
            onZoom: () => ZoomDetailScreen.open(
              context,
              title: result.isFound ? result.sensorName : '센서 찾기 결과',
              child: Text(
                result.reason,
                style: appText(fontSize: 15, height: 1.6, color: Colors.black87),
              ),
            ),
            child: Text(
              result.reason,
              style: appText(fontSize: 14, height: 1.5, color: Colors.black87),
            ),
          ),
          if (result.candidates.isNotEmpty)
            ExpandableBar(
              label: '후보',
              title: '비슷한 센서 ${result.candidates.length}개',
              color: Colors.blueGrey,
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final name in result.candidates)
                    Chip(
                      label: Text(name, style: appText(fontSize: 13)),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
