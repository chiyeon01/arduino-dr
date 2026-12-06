import 'package:arduino_checker/debug/sample_wiring.dart';
import 'package:arduino_checker/models/arduino_file.dart';
import 'package:arduino_checker/models/diagnosis_result.dart';
import 'package:arduino_checker/models/picked_photo.dart';
import 'package:arduino_checker/screens/diagnosis_screen.dart';
import 'package:arduino_checker/screens/wiring_capture_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('샘플마다 촬영 화면과 같은 5방향 사진을 읽는다', () async {
    expect(sampleWiringCases.length, 6);
    expect(sampleWiringCases.where((c) => !c.wrong).length, 1);
    for (final sample in sampleWiringCases) {
      final photos = await sample.loadPhotos();
      expect(photos.length, wiringShots.length);
      for (var i = 0; i < photos.length; i++) {
        expect(photos[i].side, wiringShots[i].direction);
        expect(photos[i].mediaType, 'image/jpeg');
        // JPEG 시작 바이트
        expect(photos[i].bytes.sublist(0, 2), [0xFF, 0xD8]);
      }
    }
  });

  testWidgets('촬영 화면에서 샘플을 고르면 사진 5장을 돌려준다', (tester) async {
    List<PickedPhoto>? result;
    lastSampleWiring = null;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            result = await Navigator.push<List<PickedPhoto>>(
              context,
              MaterialPageRoute(builder: (_) => WiringCaptureScreen()),
            );
          },
          child: Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    // 테스트에는 카메라가 없어서 시간 제한 뒤 한 장씩 고르는 화면이 된다.
    await tester.pump(Duration(seconds: 6));
    await tester.pumpAndSettle();

    await tester.tap(find.text('샘플 사진'));
    await tester.pump(Duration(milliseconds: 500));
    await tester.ensureVisible(find.text('샘플 1'));
    await tester.pump(Duration(milliseconds: 300));
    await tester.tap(find.text('샘플 1'));
    // 에셋을 실제로 읽는 동안 기다린다.
    for (var i = 0; i < 60 && result == null; i++) {
      await tester.runAsync(() => Future.delayed(Duration(milliseconds: 50)));
      await tester.pump(Duration(milliseconds: 100));
    }

    expect(result?.length, 5);
    expect(lastSampleWiring?.id, 'case1_led_d12');
    await tester.pumpAndSettle();
  });

  testWidgets('진단 화면에 샘플 정답 카드를 보여준다', (tester) async {
    final sample = sampleWiringCases[1];
    await tester.pumpWidget(MaterialApp(
      home: DiagnosisScreen(
        board: 'Arduino Uno',
        files: [ArduinoFile(name: 'led_button.ino', content: 'void setup(){}')],
        photos: [],
        sample: sample,
        diagnose: (_, _, _) async => DiagnosisResult(
          summary: 'LED 선이 D12에 꽂혀 있어요',
          problems: [],
          wiring: [],
          checks: [],
          photoIssues: '',
        ),
      ),
    ));
    await tester.pump(Duration(milliseconds: 500));
    await tester.pump(Duration(milliseconds: 500));
    await tester.scrollUntilVisible(
      find.textContaining('샘플 정답'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('샘플 정답'), findsOneWidget);
    expect(find.textContaining('D12'), findsWidgets);
  });
}
