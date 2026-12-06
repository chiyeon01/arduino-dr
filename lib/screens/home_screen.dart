import 'package:arduino_checker/constants/fonts.dart';
import 'package:arduino_checker/constants/colors.dart';
import 'package:arduino_checker/widgets/menu_button.dart';
import 'package:arduino_checker/widgets/rotating_text.dart';
import 'package:arduino_checker/widgets/app_background.dart';
import 'package:arduino_checker/widgets/goo_tags.dart';
import 'package:arduino_checker/widgets/app_title.dart';
import 'package:flutter/material.dart';

import 'error_check_screen.dart';
import 'sensor_guide_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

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
        title: AppTitle(),
      ),
      body: AppBackground(
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Header(),
                SizedBox(height: 40),
                MenuButton(
                  label: '센서 사용법',
                  description: '센서 연결법과 예제 코드',
                  icon: Icons.sensors,
                  isPrimary: false,
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => SensorGuideScreen()),
                  ),
                ),
                SizedBox(height: 16),
                MenuButton(
                  label: '아두이노 오류 판단',
                  description: '코드와 사진으로 배선 진단',
                  icon: Icons.build_circle_outlined,
                  isPrimary: true,
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => ErrorCheckScreen()),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GooTags(tags: ['AI 배선', '센서 사용법', '오류 판단']),
        SizedBox(height: 16),
        Text(
          '무엇을 도와드릴까요?',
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
            '코드는 맞는데 안 움직이나요?',
            '배선 문제, AI가 찾아드려요',
            '사진 몇 장이면 진단 끝',
            '센서 연결법도 바로 알려드려요',
            '빵판 배선, 이제 헷갈리지 마세요',
          ],
          style: appText(fontSize: 15, height: 1.5, color: Colors.black54),
        ),
      ],
    );
  }
}
