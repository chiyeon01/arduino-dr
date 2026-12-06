import 'package:arduino_checker/constants/fonts.dart';
import 'package:arduino_checker/constants/colors.dart';
import 'package:arduino_checker/models/arduino_sensor.dart';
import 'package:arduino_checker/widgets/menu_button.dart';
import 'package:arduino_checker/widgets/sensor_search_dialog.dart';
import 'package:flutter/cupertino.dart';
import 'package:arduino_checker/widgets/rotating_text.dart';
import 'package:arduino_checker/widgets/app_background.dart';
import 'package:arduino_checker/widgets/app_title.dart';
import 'package:flutter/material.dart';

import 'sensor_photo_screen.dart';
import 'sensor_usage_screen.dart';

class SensorGuideScreen extends StatelessWidget {
  const SensorGuideScreen({super.key});

  Future<void> openSensorSearch(BuildContext context) async {
    final request = await showCupertinoDialog<SensorRequest>(
      context: context,
      barrierDismissible: true,
      builder: (_) => SensorSearchDialog(),
    );
    if (request == null || !context.mounted) return;

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => SensorUsageScreen(request: request)),
    );
  }

  @override
  Widget build(BuildContext context) {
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
        title: AppTitle(subtitle: 'Sensor Guide'),
      ),
      body: AppBackground(
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '어떤 센서인가요?',
                  style: appText(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                    color: Colors.black87,
                  ),
                ),
                SizedBox(height: 8),
                RotatingText(
                  texts: [
                    '모르면 사진으로 찾아요',
                    '알면 이름으로 검색해요',
                    '연결법과 예제 코드까지 한 번에',
                    '배선 구조도로 한눈에 확인해요',
                    '목록에 없으면 링크로 물어봐요',
                  ],
                  style: appText(
                    fontSize: 15,
                    height: 1.5,
                    color: Colors.black54,
                  ),
                ),
                SizedBox(height: 40),
                MenuButton(
                  label: '센서 사진 찍기',
                  description: '이름을 모를 때',
                  icon: Icons.photo_camera_outlined,
                  isPrimary: false,
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => SensorPhotoScreen()),
                  ),
                ),
                SizedBox(height: 16),
                MenuButton(
                  label: '센서 찾기',
                  description: '이름을 알 때',
                  icon: Icons.search_rounded,
                  isPrimary: true,
                  onPressed: () => openSensorSearch(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
