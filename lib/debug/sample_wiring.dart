import 'package:arduino_checker/models/picked_photo.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 카메라 없이(PC 등) 오류 판단을 시험하는 샘플 배선 사진.
///
/// 코드는 lib/arduino_example/led_button/led_button.ino 를 그대로 쓰고,
/// 사진은 일부러 틀리게 꽂은 그림이다. [answer]가 정답(무엇이 틀렸는지)이라
/// 진단 결과와 비교해서 AI가 잘 찾는지 볼 수 있다.
/// 사진은 assets/sample_wiring/(케이스 id)/ 에 있다. (tools/make_wiring_samples.py 로 다시 만들 수 있다)
class SampleWiringCase {
  final String id;
  final String title;

  /// 일부러 틀린 배선이면 true. 정상(대조군)이면 false.
  final bool wrong;

  /// 정답: 무엇이 틀렸고 어떻게 고치는지.
  final String answer;

  const SampleWiringCase({
    required this.id,
    required this.title,
    required this.wrong,
    required this.answer,
  });

  /// 촬영 화면의 5방향(wiringShots 순서)과 같은 순서의 파일 이름.
  static const shots = [
    ('top', '위에서'),
    ('right45', '오른쪽 45°'),
    ('right90', '오른쪽 90°'),
    ('left45', '왼쪽 45°'),
    ('left90', '왼쪽 90°'),
  ];

  /// 에셋에서 사진 5장을 읽어 촬영한 것처럼 돌려준다.
  Future<List<PickedPhoto>> loadPhotos({AssetBundle? bundle}) async {
    final assets = bundle ?? rootBundle;
    return [
      for (final (file, side) in shots)
        PickedPhoto(
          bytes: (await assets.load('assets/sample_wiring/$id/$file.jpg'))
              .buffer
              .asUint8List(),
          mediaType: 'image/jpeg',
          side: side,
        ),
    ];
  }
}

/// 샘플 사진 버튼을 보여줄지. 디버그 실행이거나 카메라가 없는 PC·웹이면 보여준다.
bool get showSampleWiring =>
    kDebugMode ||
    kIsWeb ||
    !(defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

/// 테스트할 샘플 목록. case0은 정상 배선(대조군), 나머지는 일부러 틀린 배선.
const sampleWiringCases = [
  SampleWiringCase(
    id: 'case0_correct',
    title: '정상 배선 (대조군)',
    wrong: false,
    answer:
        '틀린 곳 없음. 코드와 똑같이 D13→220Ω→LED(+), LED(-)→GND, D2→버튼→(대각선)GND로 꽂혀 있다. AI가 문제를 지어내지 않는지(오탐) 본다.',
  ),
  SampleWiringCase(
    id: 'case1_led_d12',
    title: 'LED 선이 D12에 꽂힘',
    wrong: true,
    answer:
        '노란 선이 D13이 아니라 바로 옆 D12에 꽂혀 있다. 코드는 LED_PIN = 13이라 버튼을 눌러도 LED가 켜지지 않는다. (고치기: 노란 선을 D13으로 옮긴다)',
  ),
  SampleWiringCase(
    id: 'case2_led_reversed',
    title: 'LED 방향이 거꾸로',
    wrong: true,
    answer:
        'LED가 거꾸로 꽂혀 있다. 긴(구부러진) 다리(+)가 GND 선 쪽 10번 줄에, 짧은 다리(-, 몸통 테두리가 평평한 쪽)가 저항 쪽 9번 줄에 있다. LED는 한쪽으로만 전기가 흘러서 켜지지 않는다. (고치기: LED를 돌려 꽂는다)',
  ),
  SampleWiringCase(
    id: 'case3_button_no_gnd',
    title: '버튼 GND 선 빠짐',
    wrong: true,
    answer:
        '버튼 반대쪽 다리(j22)에서 GND(-) 레일로 가는 파란 선이 없다. 버튼을 눌러도 D2가 LOW가 되지 않아 LED가 켜지지 않는다. (고치기: j22 근처 → 아래 - 레일로 선을 꽂는다)',
  ),
  SampleWiringCase(
    id: 'case4_led_gnd_offset',
    title: 'LED GND 선이 한 칸 옆',
    wrong: true,
    answer:
        'LED 짧은 다리는 10번 줄(a10)인데, GND(- 레일)로 가는 검은 선은 한 칸 옆 11번 줄(d11)에 꽂혀 있다. LED(-)가 GND에 닿지 않아 켜지지 않는다. (고치기: 검은 선을 d10으로 한 칸 옮긴다)',
  ),
  SampleWiringCase(
    id: 'case5_gnd_on_5v',
    title: '아래 GND 선이 5V에 꽂힘',
    wrong: true,
    answer:
        '보드 아래쪽 POWER 헤더에서 검은 선이 GND가 아니라 바로 옆 5V에 꽂혀 있다. 그래서 아래 - 레일이 실제로는 5V가 되고, 버튼을 눌러도 D2가 HIGH 그대로라 LED가 켜지지 않는다. (고치기: 검은 선을 한 칸 오른쪽 GND로 옮긴다)',
  ),
];

/// 촬영 화면에서 마지막으로 고른 샘플. 진단 화면에 정답 카드를 보여주려고 쓴다.
/// 촬영 화면을 열기 전에 null로 비운다. 실제로 찍으면 null 그대로.
SampleWiringCase? lastSampleWiring;
