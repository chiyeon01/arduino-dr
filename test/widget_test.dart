import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:arduino_checker/main.dart';
import 'package:arduino_checker/models/arduino_file.dart';
import 'package:arduino_checker/models/arduino_sensor.dart';
import 'package:arduino_checker/models/check_result.dart';
import 'package:arduino_checker/screens/error_check_screen.dart';
import 'package:arduino_checker/screens/sensor_guide_screen.dart';
import 'package:arduino_checker/screens/sensor_photo_screen.dart';
import 'package:arduino_checker/screens/sensor_usage_screen.dart';
import 'package:arduino_checker/widgets/sensor_search_dialog.dart';
import 'package:arduino_checker/widgets/wiring_diagram.dart';
import 'package:arduino_checker/widgets/expandable_bar.dart';
import 'package:arduino_checker/constants/arduino_sensors.dart';
import 'package:arduino_checker/prompts/sensor_find_prompt.dart';
import 'package:arduino_checker/services/page_reader.dart';
import 'package:arduino_checker/utils/sensor_photo_ai.dart';
import 'package:arduino_checker/screens/sensor_camera_screen.dart';
import 'package:arduino_checker/prompts/sensor_photo_prompt.dart';
import 'package:arduino_checker/prompts/wiring_diagnosis_prompt.dart';
import 'package:arduino_checker/models/diagnosis_result.dart';
import 'package:arduino_checker/screens/wiring_capture_screen.dart';
import 'package:arduino_checker/utils/scan_tracker.dart';
import 'package:arduino_checker/widgets/scan_camera.dart';
import 'package:arduino_checker/screens/diagnosis_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/cupertino.dart';
import 'package:arduino_checker/widgets/pressable_3d.dart';
import 'package:arduino_checker/constants/fonts.dart';
import 'package:arduino_checker/widgets/rotating_text.dart';
import 'package:arduino_checker/widgets/link_text.dart';

void main() {
  // 테스트에는 인터넷이 없으니 구글 폰트를 받지 않고 기본 글꼴로 그린다.
  setUpAll(() => AppFonts.enabled = false);

  testWidgets('입체 버튼은 누르는 동안 내려가고, 뗀 뒤에 동작한다', (tester) async {
    var pressedCount = 0;

    await tester.pumpWidget(MaterialApp(
      home: Center(
        child: Pressable3D(
          onPressed: () => pressedCount++,
          depthColor: Colors.black,
          depth: 6,
          child: SizedBox(width: 100, height: 40, child: Text('버튼')),
        ),
      ),
    ));

    final restTop = tester.getTopLeft(find.text('버튼')).dy;
    final gesture = await tester.startGesture(tester.getCenter(find.text('버튼')));
    await tester.pumpAndSettle();

    expect(tester.getTopLeft(find.text('버튼')).dy, greaterThan(restTop + 4));
    expect(pressedCount, 0);

    await gesture.up();
    await tester.pumpAndSettle();

    expect(tester.getTopLeft(find.text('버튼')).dy, closeTo(restTop, 0.5));
    expect(pressedCount, 1);
  });

  testWidgets('홈 화면 버튼으로 각 페이지 이동', (tester) async {
    await tester.pumpWidget(ArduinoCheckerApp());

    expect(find.text(' Dr.'), findsOneWidget);

    await tester.tap(find.text('센서 사용법'));
    await tester.pumpAndSettle();
    expect(find.byType(SensorGuideScreen), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('아두이노 오류 판단'));
    await tester.pumpAndSettle();
    expect(find.byType(ErrorCheckScreen), findsOneWidget);
  });

  Pressable3D startButton(WidgetTester tester) => tester.widget<Pressable3D>(
        find.widgetWithText(Pressable3D, '촬영하고 진단 시작'),
      );

  testWidgets('파일이 없으면 진단 시작 버튼이 비활성화', (tester) async {
    await tester.pumpWidget(MaterialApp(home: ErrorCheckScreen()));

    expect(find.text('아두이노 파일 선택'), findsOneWidget);
    expect(startButton(tester).onPressed, isNull);
  });

  testWidgets('오류가 있는 파일이 있으면 비활성화, 빼면 활성화', (tester) async {
    tester.view.physicalSize = Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // Claude API 대신 쓰는 가짜 검사기: helper.cpp 2줄에 오류가 있다고 답한다.
    Future<ProjectCheckResult> fakeCheck(
      List<ArduinoFile> files,
      String board,
    ) async {
      return ProjectCheckResult(
        fileErrors: {
          for (final file in files)
            file.name: file.name == 'helper.cpp'
                ? [SyntaxError(line: 2, message: '문장 끝에 세미콜론(;)이 없어요.')]
                : [],
        },
        projectErrors: [],
        summary: '검사 완료',
      );
    }

    await tester.pumpWidget(MaterialApp(
      home: ErrorCheckScreen(
        checkProject: fakeCheck,
        initialFiles: [
          ArduinoFile(
            name: 'sketch.ino',
            content: 'void setup() {\n  pinMode(13, OUTPUT);\n}\nvoid loop() {}',
          ),
          ArduinoFile(
            name: 'helper.cpp',
            content: 'int add(int a, int b) {\n  return a + b\n}',
          ),
        ],
      ),
    ));
    await tester.pump();

    expect(startButton(tester).onPressed, isNull);
    expect(find.text('3줄 · 오류 1개'), findsOneWidget);
    expect(find.text('검사 완료'), findsOneWidget);
    expect(find.text('2줄'), findsOneWidget);

    await tester.tap(find.byTooltip('파일 빼기').last);
    await tester.pump();
    await tester.pump();

    expect(find.text('helper.cpp'), findsNothing);
    expect(startButton(tester).onPressed, isNotNull);
  });

  testWidgets('보드 칩을 누르면 선택된다', (tester) async {
    await tester.pumpWidget(MaterialApp(home: ErrorCheckScreen()));

    await tester.tap(find.text('Nano'));
    await tester.pump();
    expect(
      tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Nano')).selected,
      isTrue,
    );
  });

  testWidgets('센서 사진 찍기를 누르면 앞면부터 찍으라는 카메라 화면이 열린다', (tester) async {
    await tester.pumpWidget(MaterialApp(home: SensorGuideScreen()));

    await tester.tap(find.text('센서 사진 찍기'));
    await tester.pumpAndSettle();
    expect(find.byType(SensorPhotoScreen, skipOffstage: false), findsOneWidget);
    expect(find.byType(SensorCameraScreen), findsOneWidget);
    expect(find.text('네모칸에 센서 앞면을 맞춰주세요'), findsOneWidget);
    expect(find.text('Sensor Front (1/2)'), findsOneWidget);
  });

  testWidgets('사진을 찍으면 센서를 알아내고 사용법 화면으로 간다', (tester) async {
    tester.view.physicalSize = Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // 1x1 투명 PNG
    final pngBytes = Uint8List.fromList([
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
      0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
      0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
      0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
      0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
      0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
    ]);

    List<PickedPhoto>? sent;
    await tester.pumpWidget(MaterialApp(
      home: SensorPhotoScreen(
        takePhotos: (context) async => [
          PickedPhoto(bytes: pngBytes, mediaType: 'image/png', side: '앞면'),
          PickedPhoto(bytes: pngBytes, mediaType: 'image/png', side: '뒷면'),
        ],
        identify: (photos) async {
          sent = photos;
          return SensorPhotoResult(
            sensorName: 'HC-SR04 초음파 거리 센서',
            matchedSensor: arduinoSensors.first,
            confidence: 'high',
            reason: '기판에 HC-SR04라고 적혀 있어요.',
          );
        },
      ),
    ));
    await tester.pumpAndSettle();

    expect(sent?.map((photo) => photo.side).toList(), ['앞면', '뒷면']);
    expect(find.text('뒷면'), findsOneWidget);
    expect(find.text('HC-SR04 초음파 거리 센서'), findsOneWidget);
    expect(find.text('확실해요'), findsOneWidget);
    expect(find.text('사용법 보기'), findsOneWidget);

    final request = SensorPhotoAi.toRequest(SensorPhotoResult(
      sensorName: 'HC-SR04',
      matchedSensor: arduinoSensors.first,
      confidence: 'high',
      reason: '',
    ));
    expect(request.sensor, arduinoSensors.first);

    final unknown = SensorPhotoAi.toRequest(
      SensorPhotoResult(sensorName: '이상한 센서', confidence: 'low', reason: ''),
    );
    expect(unknown.url, '');
    expect(await PageReader.candidateUrls(unknown), isEmpty);
    expect(buildSensorFindMessage(unknown, null, []), contains('참고 문서가 없어요'));
  });

  testWidgets('센서 찾기는 Cupertino 다이얼로그로 열리고 검색된다', (tester) async {
    await tester.pumpWidget(MaterialApp(home: SensorGuideScreen()));

    await tester.tap(find.text('센서 찾기'));
    await tester.pumpAndSettle();
    expect(find.byType(CupertinoPopupSurface), findsOneWidget);
    expect(find.byType(SensorSearchDialog), findsOneWidget);

    await tester.enterText(find.byType(CupertinoSearchTextField), '초음파');
    await tester.pump();
    expect(find.text('초음파 거리 센서 (HC-SR04 비슷한 센서)'), findsOneWidget);
    expect(find.text('모듈리노 빛 센서'), findsNothing);
  });

  testWidgets('목록에 없으면 링크를 붙여서 고를 수 있다', (tester) async {
    SensorRequest? picked;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            picked = await showCupertinoDialog<SensorRequest>(
              context: context,
              builder: (_) => SensorSearchDialog(),
            );
          },
          child: Text('열기'),
        ),
      ),
    ));

    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(CupertinoSearchTextField), 'zzz없는센서');
    await tester.pump();
    expect(find.text('검색 결과가 없어요.\n아래에서 링크를 붙여주세요.'), findsOneWidget);

    await tester.tap(find.text('찾는 센서가 없나요? 링크 붙이기'));
    await tester.pump();

    final fields = find.byType(CupertinoTextField);
    await tester.enterText(fields.last, 'not a link');
    await tester.tap(find.text('확인'));
    await tester.pump();
    expect(find.text('http:// 또는 https://로 시작하는 주소를 넣어주세요.'), findsOneWidget);

    await tester.enterText(fields.last, 'https://example.com/sensor');
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();

    expect(picked?.url, 'https://example.com/sensor');
    expect(picked?.name, 'zzz없는센서');
    expect(picked?.sensor, isNull);
  });

  testWidgets('센서 사용법 화면은 AI 답을 보여준다', (tester) async {
    Future<SensorGuideResult> fakeExplain(SensorRequest request) async {
      return SensorGuideResult(
        sensorName: 'HC-SR04',
        summary: '초음파로 거리를 재요.',
        pins: [
          SensorPin(
            sensorPin: 'VCC',
            arduinoPin: '5V',
            description: '전원',
            wireColor: 'red',
          ),
          SensorPin(
            sensorPin: 'OUT',
            arduinoPin: 'D2',
            description: '신호',
            part: '10kΩ 저항',
          ),
        ],
        code: 'void setup() {}\nvoid loop() {}',
        tips: ['VCC와 GND를 바꿔 꽂지 마세요.'],
      );
    }

    tester.view.physicalSize = Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: SensorUsageScreen(
        request: SensorRequest(name: 'HC-SR04', url: 'https://example.com'),
        explain: fakeExplain,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('초음파로 거리를 재요.'), findsOneWidget);
    expect(find.text('5V'), findsOneWidget);
    expect(find.text('VCC와 GND를 바꿔 꽂지 마세요.'), findsOneWidget);
    expect(find.byType(WiringDiagram), findsOneWidget);
    expect(find.text('선 중간에 10kΩ 저항를 끼워요.'), findsOneWidget);
  });

  test('목록 센서는 공식 문서의 원본 마크다운을 먼저 읽는다', () async {
    final sensor = arduinoSensors.first;
    final request =
        SensorRequest(name: sensor.name, url: sensor.url, sensor: sensor);

    final urls = await PageReader.candidateUrls(request);
    expect(urls.first,
        'https://raw.githubusercontent.com/arduino/docs-content/main/content/built-in-examples/06.sensors/Ping/Ping.md');
    expect(urls.last, sensor.url);

    final withDocument = buildSensorFindMessage(request, '문서 내용', urls);
    expect(withDocument, contains('<document'));
    expect(withDocument, isNot(contains('읽을 주소')));

    final withoutDocument = buildSensorFindMessage(request, null, urls);
    expect(withoutDocument, contains('읽을 주소: ${urls.first}'));
  });

  test('사진 메시지는 앞면과 뒷면을 이름표와 함께 보낸다', () {
    final message = buildSensorPhotoMessage([
      SensorPhotoInput(base64Image: 'AAA', mediaType: 'image/jpeg', side: '앞면'),
      SensorPhotoInput(base64Image: 'BBB', mediaType: 'image/jpeg', side: '뒷면'),
    ], ['Ping Ultrasonic Range Finder']);

    expect(message[0]['text'], '앞면 사진:');
    expect(message[1]['type'], 'image');
    expect(message[2]['text'], '뒷면 사진:');
    expect(message[3]['source']['data'], 'BBB');
    expect(message.last['text'], contains('- Ping Ultrasonic Range Finder'));
  });

  testWidgets('오류 판단 촬영은 보드·빵판 네모칸과 안내로 시작한다', (tester) async {
    await tester.pumpWidget(MaterialApp(home: WiringCaptureScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Top (1/5)'), findsOneWidget);
    expect(find.text('보드와 빵판을 네모칸에 맞춰 위에서 찍어주세요'), findsOneWidget);
    expect(find.text('아두이노 보드'), findsOneWidget);
    expect(find.text('빵판'), findsOneWidget);
  });

  test('촬영 순서: 위 → 시계 방향 2장 → 반시계 방향 2장', () {
    expect(wiringShots.map((shot) => shot.direction).toList(),
        ['위에서', '오른쪽 45°', '오른쪽 90°', '왼쪽 45°', '왼쪽 90°']);
    expect(wiringShots[1].banner, '시계 방향으로 돌리세요');
    expect(wiringShots[3].banner, '반시계 방향으로 돌리세요');

    // 세로 화면에서는 보드가 위, 빵판이 아래이고 서로 겹치지 않는다.
    final frames = boardAndBreadboardFrames(Size(400, 700));
    expect(frames.length, 2);
    expect(frames[0].rect.bottom, lessThan(frames[1].rect.top));
    for (final frame in frames) {
      expect(Rect.fromLTWH(0, 0, 400, 700).contains(frame.rect.bottomRight - Offset(1, 1)), isTrue);
    }
    final wide = boardAndBreadboardFrames(Size(900, 500));
    expect(wide[0].rect.right, lessThan(wide[1].rect.left));
  });

  test('진단 메시지에는 줄 번호가 붙은 코드와 방향 이름표가 붙은 사진이 들어간다', () {
    final message = buildWiringDiagnosisMessage(
      'Uno',
      [ArduinoFile(name: 'sketch.ino', content: 'void setup() {}\nvoid loop() {}')],
      [
        for (final shot in wiringShots)
          DiagnosisPhotoInput(base64Image: 'X', mediaType: 'image/jpeg', direction: shot.direction),
      ],
    );
    expect(message.first['text'], contains('2| void loop() {}'));
    expect(message.where((block) => block['type'] == 'image').length, 5);
    expect(message[1]['text'], '위에서 사진:');
    expect(message[3]['text'], '오른쪽 45° 사진:');
  });

  testWidgets('진단 결과 화면은 문제와 고치는 법을 보여준다', (tester) async {
    tester.view.physicalSize = Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: DiagnosisScreen(
        board: 'Uno',
        files: [ArduinoFile(name: 'sketch.ino', content: 'void setup() {}')],
        photos: [],
        diagnose: (board, files, photos) async => DiagnosisResult(
          summary: 'LED가 다른 핀에 꽂혀 있어요.',
          problems: [
            DiagnosisProblem(
              title: 'LED가 7번 핀에 꽂혀 있어요',
              detail: '코드는 13번 핀을 써요.',
              fix: '노란 선을 13번 핀에 꽂아주세요.',
            ),
          ],
          checks: ['GND 선을 확인해주세요.'],
          wiring: [WireConnection(from: 'D7', to: '빵판 10열', color: '노랑')],
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('LED가 다른 핀에 꽂혀 있어요.'), findsOneWidget);
    expect(find.text('LED가 7번 핀에 꽂혀 있어요'), findsOneWidget);
    expect(find.text('고치는 법: 노란 선을 13번 핀에 꽂아주세요.'), findsOneWidget);
    expect(find.text('꼭 고쳐야 해요'), findsOneWidget);

    // 사진에서 찾은 연결은 접혀 있다가 누르면 펼쳐진다.
    expect(find.text('D7'), findsNothing);
    await tester.tap(find.text('연결'));
    await tester.pumpAndSettle();
    expect(find.text('D7'), findsOneWidget);
  });

  testWidgets('진단 결과: 문제 바 접기·크게 보기·맞는 구조도 그리기', (tester) async {
    tester.view.physicalSize = Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: DiagnosisScreen(
        board: 'Uno',
        files: [ArduinoFile(name: 'sketch.ino', content: 'void setup() {}')],
        photos: [],
        diagnose: (board, files, photos) async => DiagnosisResult(
          summary: 'LED가 다른 핀에 꽂혀 있어요.',
          problems: [
            DiagnosisProblem(title: '첫 문제', detail: '첫 설명', fix: '첫 고침'),
            DiagnosisProblem(
              title: '둘째 문제',
              detail: '둘째 설명',
              fix: '둘째 고침',
              severity: 'medium',
            ),
          ],
          correctWiring: [
            CorrectWire(
              part: 'LED',
              partPin: '+ 긴 다리',
              arduinoPin: 'D13',
              inlinePart: '220Ω 저항',
            ),
            CorrectWire(
              part: 'LED',
              partPin: '- 짧은 다리',
              arduinoPin: 'GND',
              wireColor: 'black',
            ),
          ],
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('문제 1'), findsOneWidget);
    expect(find.text('문제 2'), findsOneWidget);
    // 첫 문제만 펼쳐져 있다.
    expect(find.text('첫 설명'), findsOneWidget);
    expect(find.text('둘째 설명'), findsNothing);

    await tester.tap(find.text('문제 2'));
    await tester.pumpAndSettle();
    expect(find.text('둘째 설명'), findsOneWidget);

    // 크게 보기
    await tester.tap(find.text('크게 보기').first);
    await tester.pumpAndSettle();
    expect(find.byType(ZoomDetailScreen), findsOneWidget);
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();

    // 맞는 구조도 그리기
    await tester.tap(find.text('맞는 구조도 그리기'));
    await tester.pumpAndSettle();
    expect(find.byType(WiringDiagram), findsOneWidget);
    expect(find.text('D13 → 220Ω 저항 → LED + 긴 다리'), findsOneWidget);
  });
  test('Face ID식 스캔: 오른쪽으로 50%, 가운데를 지나 왼쪽으로 100%', () {
    final tracker = ScanTracker(targetDegrees: 50, shotCount: 4);
    expect(tracker.phase, ScanPhase.right);
    expect(tracker.progress, 0);

    // 오른쪽으로 25° → 25%, 첫 사진을 찍을 때
    tracker.addRotation(-25, 0);
    expect(tracker.progress, closeTo(0.25, 1e-9));
    expect(tracker.needsCapture, isTrue);

    // 사진을 찍기 전에는 더 돌려도 25%에서 멈춘다.
    tracker.addRotation(-10, 0);
    expect(tracker.progress, closeTo(0.25, 1e-9));
    tracker.markCaptured();
    expect(tracker.progress, closeTo(0.35, 1e-9));

    tracker.addRotation(-15, 0);
    expect(tracker.needsCapture, isTrue);
    tracker.markCaptured();
    expect(tracker.phase, ScanPhase.left);
    expect(tracker.progress, closeTo(0.5, 1e-9));

    // 오른쪽 끝(-50°)에서 가운데로 돌아오는 동안은 오르지 않는다.
    tracker.addRotation(30, 0);
    expect(tracker.stillOnRightSide, isTrue);
    expect(tracker.progress, closeTo(0.5, 1e-9));
    tracker.addRotation(20, 0);
    expect(tracker.progress, closeTo(0.5, 1e-9));

    // 왼쪽으로 25° → 75%, 50° → 100%
    tracker.addRotation(25, 0);
    expect(tracker.progress, closeTo(0.75, 1e-9));
    tracker.markCaptured();
    tracker.addRotation(25, 0);
    expect(tracker.needsCapture, isTrue);
    tracker.markCaptured();
    expect(tracker.phase, ScanPhase.done);
    expect(tracker.progress, 1);
  });

  test('스캔은 휴대폰을 쥔 방향에 따라 z축 회전도 센다', () {
    final tracker = ScanTracker(targetDegrees: 40, shotCount: 4);
    tracker.addRotation(1, 20);
    tracker.markCaptured();
    tracker.addRotation(0, 20);
    tracker.markCaptured();
    // 오른쪽이 z축 +방향이었으니, 왼쪽은 z축 -방향
    tracker.addRotation(0, -60);
    expect(tracker.progress, closeTo(0.75, 1e-9));
  });

  testWidgets('스캔 화면은 % 와 돌릴 방향을 보여준다', (tester) async {
    final animation = AnimationController(vsync: tester, duration: Duration(seconds: 1));
    addTearDown(animation.dispose);
    Future<void> show(double progress, ScanPhase phase, {bool stillOnRight = false}) =>
        tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: ScanRingOverlay(
              progress: progress,
              phase: phase,
              stillOnRightSide: stillOnRight,
              arrowAnimation: animation,
            ),
          ),
        ));

    await show(0.37, ScanPhase.right);
    expect(find.text('37%'), findsOneWidget);
    expect(find.text('오른쪽으로 천천히 돌리세요'), findsOneWidget);

    await show(0.5, ScanPhase.left, stillOnRight: true);
    expect(find.text('가운데를 지나 왼쪽으로 돌리세요'), findsOneWidget);

    await show(1, ScanPhase.done);
    expect(find.text('100%'), findsOneWidget);
    expect(find.text('스캔 완료!'), findsOneWidget);
  });

  testWidgets('작은 글씨 문구는 3초마다 다음 문구로 바뀐다', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: RotatingText(texts: ['하나', '둘', '셋'])),
    ));
    expect(find.text('하나'), findsOneWidget);

    await tester.pump(Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('하나'), findsNothing);
    expect(find.text('둘'), findsOneWidget);

    await tester.pump(Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('셋'), findsOneWidget);

    await tester.pump(Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('하나'), findsOneWidget);
  });

  testWidgets('배선 구조도를 누르면 확대 화면이 열린다', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: WiringDiagram(
          board: 'Arduino Uno',
          sensorName: 'HC-SR04',
          pins: [
            SensorPin(sensorPin: 'VCC', arduinoPin: '5V', description: '', wireColor: 'red'),
            SensorPin(sensorPin: 'Trig', arduinoPin: 'D9', description: ''),
          ],
        ),
      ),
    ));

    await tester.tap(find.byType(WiringDiagram));
    await tester.pumpAndSettle();
    expect(find.byType(WiringDiagramZoomScreen), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(find.text('HC-SR04 Wiring'), findsOneWidget);
  });

  testWidgets('참고한 링크를 누르면 그 주소를 연다', (tester) async {
    String? opened;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: LinkText(
          url: 'https://example.com/sensor',
          onOpen: (url) async {
            opened = url;
            return true;
          },
        ),
      ),
    ));

    await tester.tap(find.text('https://example.com/sensor'));
    await tester.pump();
    expect(opened, 'https://example.com/sensor');
  });
}
