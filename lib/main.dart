import 'package:arduino_checker/constants/colors.dart';
import 'package:arduino_checker/constants/fonts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'screens/home_screen.dart';


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // .env에서 Claude API 키를 읽는다.
  await dotenv.load(fileName: '.env');
  // 구글 폰트(Noto Sans KR)를 미리 받아둔다. 한 번 받으면 기기에 저장된다.
  await AppFonts.preload();

  runApp(const ArduinoCheckerApp());
}

class ArduinoCheckerApp extends StatelessWidget {
  const ArduinoCheckerApp({super.key});

  @override
  Widget build(BuildContext context) {
    final baseTheme = ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: mainColor),
      useMaterial3: true,
    );

    return MaterialApp(
      title: '아두이노 닥터',
      debugShowCheckedModeBanner: false,
      theme: baseTheme.copyWith(
        textTheme: AppFonts.textTheme(baseTheme.textTheme),
      ),
      home: const HomeScreen(),
    );
  }
}