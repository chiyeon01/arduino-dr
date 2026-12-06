import 'package:arduino_checker/constants/colors.dart';
import 'package:arduino_checker/debug/sample_wiring.dart';
import 'package:arduino_checker/models/diagnosis_result.dart';
import 'package:arduino_checker/models/picked_photo.dart';
import 'package:arduino_checker/utils/wiring_diagnosis_ai.dart';
import 'package:arduino_checker/widgets/guided_camera.dart';
import 'package:arduino_checker/widgets/scan_camera.dart';
import 'package:arduino_checker/widgets/app_title.dart';
import 'package:flutter/material.dart';

/// 진단용 사진 한 장을 찍을 때의 안내.
class WiringShot {
  /// 사진 이름표이자 찍는 방향. (예: 위에서, 오른쪽 45°)
  final String direction;

  /// 앱바 제목에 쓰는 영어 이름. (예: Top, Right 45°)
  final String title;
  final String guide;

  /// 카메라를 어느 쪽으로 돌릴지 알려주는 안내. 없으면 null.
  final String? banner;
  final IconData? bannerIcon;

  const WiringShot({
    required this.direction,
    required this.title,
    required this.guide,
    this.banner,
    this.bannerIcon,
  });
}

/// 진단에 쓰는 사진 5장. 위에서 1장, 시계 방향으로 돌며 2장, 반시계 방향으로 돌며 2장.
final List<WiringShot> wiringShots = [
  WiringShot(
    direction: '위에서',
    title: 'Top',
    guide: '보드와 빵판을 네모칸에 맞춰 위에서 찍어주세요',
  ),
  WiringShot(
    direction: '오른쪽 45°',
    title: 'Right 45°',
    guide: '오른쪽 45°에서 보드와 빵판이 다 보이게',
    banner: '시계 방향으로 돌리세요',
    bannerIcon: Icons.rotate_right_rounded,
  ),
  WiringShot(
    direction: '오른쪽 90°',
    title: 'Right 90°',
    guide: '오른쪽 옆에서 전선 꽂힌 곳이 보이게',
    banner: '시계 방향으로 조금 더 돌리세요',
    bannerIcon: Icons.rotate_right_rounded,
  ),
  WiringShot(
    direction: '왼쪽 45°',
    title: 'Left 45°',
    guide: '왼쪽 45°에서 보드와 빵판이 다 보이게',
    banner: '반시계 방향으로 돌리세요',
    bannerIcon: Icons.rotate_left_rounded,
  ),
  WiringShot(
    direction: '왼쪽 90°',
    title: 'Left 90°',
    guide: '왼쪽 옆에서 전선 꽂힌 곳이 보이게',
    banner: '반시계 방향으로 조금 더 돌리세요',
    bannerIcon: Icons.rotate_left_rounded,
  ),
];

/// 아두이노 보드 자리와 빵판 자리 네모칸 두 개.
/// 세로 화면이면 위아래로, 가로 화면이면 옆으로 놓는다.
List<GuideFrame> boardAndBreadboardFrames(Size size) {
  // Uno 보드는 약 69x53mm, 하프 빵판은 약 83x55mm
  const boardRatio = 69 / 53;
  const breadboardRatio = 83 / 55;
  const gap = 14.0;

  if (size.width < size.height) {
    final top = 130.0;
    final available = size.height - top - 20;
    var boardWidth = size.width * 0.6;
    var breadboardWidth = size.width * 0.8;
    // 높이가 모자라면 같이 줄인다.
    final needed =
        boardWidth / boardRatio + breadboardWidth / breadboardRatio + gap;
    if (needed > available) {
      final scale = available / needed;
      boardWidth *= scale;
      breadboardWidth *= scale;
    }
    final boardHeight = boardWidth / boardRatio;
    final breadboardHeight = breadboardWidth / breadboardRatio;
    final startY = top + (available - boardHeight - breadboardHeight - gap) / 2;
    return [
      GuideFrame(
        Rect.fromLTWH(
          (size.width - boardWidth) / 2,
          startY,
          boardWidth,
          boardHeight,
        ),
        label: '아두이노 보드',
      ),
      GuideFrame(
        Rect.fromLTWH(
          (size.width - breadboardWidth) / 2,
          startY + boardHeight + gap,
          breadboardWidth,
          breadboardHeight,
        ),
        label: '빵판',
      ),
    ];
  }

  final top = 110.0;
  final available = size.height - top - 20;
  var height = available * 0.75;
  var boardWidth = height * boardRatio;
  var breadboardWidth = height * breadboardRatio;
  final needed = boardWidth + breadboardWidth + gap;
  if (needed > size.width * 0.92) {
    final scale = size.width * 0.92 / needed;
    height *= scale;
    boardWidth *= scale;
    breadboardWidth *= scale;
  }
  final startX = (size.width - boardWidth - breadboardWidth - gap) / 2;
  final y = top + (available - height) / 2;
  return [
    GuideFrame(Rect.fromLTWH(startX, y, boardWidth, height), label: '아두이노 보드'),
    GuideFrame(
      Rect.fromLTWH(startX + boardWidth + gap, y, breadboardWidth, height),
      label: '빵판',
    ),
  ];
}

/// 비스듬히 찍을 때: 보드와 빵판이 다 들어오도록 큰 네모칸 하나.
List<GuideFrame> wideFrame(Size size) {
  final top = 150.0;
  final available = size.height - top - 20;
  final width = size.width * 0.9;
  final height = (width * 0.75).clamp(0.0, available);
  return [
    GuideFrame(
      Rect.fromLTWH(
        (size.width - width) / 2,
        top + (available - height) / 2,
        width,
        height,
      ),
    ),
  ];
}

/// 오류 판단의 촬영 화면.
///
/// 아이폰 Face ID 등록처럼 카메라를 좌우로 돌리며 저절로 찍는다. ([ScanCamera])
/// 1) 보드·빵판 네모칸에 맞춰 올려놓고 "스캔 시작"을 누르면 위에서 한 장 찍고, AI가 잘 찍혔는지 확인한다.
/// 2) 오른쪽으로 돌리면 0→50%가 차며 오른쪽 45°, 90° 사진을 찍는다.
/// 3) 왼쪽으로 돌리면 50→100%가 차며 왼쪽 45°, 90° 사진을 찍는다.
/// 카메라를 쓸 수 없는 기기(Windows 등)에서는 예전처럼 한 장씩 사진을 고른다.
/// 5장을 모두 찍으면 사진 목록(`List<PickedPhoto>`)을 돌려주며 닫히고, 그만두면 null.
class WiringCaptureScreen extends StatefulWidget {
  /// 배치 확인 함수. 테스트에서는 가짜 함수로 바꿔 끼운다.
  final Future<PlacementCheckResult> Function(PickedPhoto photo) checkPlacement;

  const WiringCaptureScreen({
    super.key,
    this.checkPlacement = WiringDiagnosisAi.checkPlacement,
  });

  @override
  State<WiringCaptureScreen> createState() => _WiringCaptureScreenState();
}

class _WiringCaptureScreenState extends State<WiringCaptureScreen> {
  final photos = <PickedPhoto>[];
  bool isCheckingPlacement = false;

  /// 카메라를 못 써서 한 장씩 고르는 방식이면 true.
  bool useStepMode = false;

  WiringShot get currentShot =>
      wiringShots[photos.length.clamp(0, wiringShots.length - 1)];

  /// 한 장씩 고르는 방식에서 사진을 받았을 때.
  Future<void> onPhoto(PickedPhoto photo) async {
    if (photos.isEmpty) {
      if (await checkPlacementPhoto(photo)) addPhoto(photo);
      return;
    }
    addPhoto(photo);
  }

  /// 첫 사진(위에서)은 보드와 빵판이 잘 올려졌는지 AI가 확인한다.
  /// 그대로 진행하면 true, 다시 찍으면 false.
  Future<bool> checkPlacementPhoto(PickedPhoto photo) async {
    setState(() => isCheckingPlacement = true);

    PlacementCheckResult? result;
    String? error;
    try {
      result = await widget.checkPlacement(photo);
    } catch (e) {
      error = e.toString();
    }
    if (!mounted) return false;
    setState(() => isCheckingPlacement = false);

    if (result != null && result.ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.message.isEmpty ? '잘 찍혔어요!' : result.message),
          duration: Duration(seconds: 2),
        ),
      );
      return true;
    }

    // 잘 안 찍혔거나 확인하지 못했으면 다시 찍을지 물어본다.
    final message = result?.message ?? '사진 확인 실패 ($error)';
    final keepGoing = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('다시 찍어볼까요?'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.black54),
            child: Text('그대로 진행'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            style: TextButton.styleFrom(foregroundColor: mainColor),
            child: Text('다시 찍기'),
          ),
        ],
      ),
    );
    return keepGoing == true;
  }

  void addPhoto(PickedPhoto photo) {
    if (!mounted) return;
    setState(() => photos.add(photo));
    if (photos.length == wiringShots.length) {
      Navigator.pop(context, List<PickedPhoto>.from(photos));
    }
  }

  /// PC 테스트용: 카메라 대신 샘플 배선 사진 5장을 골라 바로 진단으로 넘긴다.
  /// 코드는 led_button.ino를 그대로 쓰고, 사진은 일부러 틀리게 꽂은 그림이다.
  Future<void> pickSample() async {
    final picked = await showModalBottomSheet<SampleWiringCase>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 4),
              child: Text(
                '샘플 배선 사진으로 테스트',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                '코드는 led_button.ino 를 불러온 뒤 고르세요. 정답은 진단 결과 아래에 나와요.',
                style: TextStyle(fontSize: 13, color: Colors.black54),
              ),
            ),
            for (final sample in sampleWiringCases)
              ListTile(
                leading: Icon(
                  sample.wrong
                      ? Icons.help_outline_rounded
                      : Icons.check_circle_outline_rounded,
                  color: sample.wrong ? mainColor : Colors.green,
                ),
                // 제목에 정답이 드러나지 않게 번호만 보여준다.
                title: Text(
                  sample.wrong ? '샘플 ${sample.id.substring(4, 5)}' : '샘플 0 (정상 배선)',
                ),
                subtitle: Text(sample.wrong ? '어딘가 틀린 배선' : '틀린 곳 없음 · 오탐 확인용'),
                onTap: () => Navigator.pop(context, sample),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;

    try {
      final samplePhotos = await picked.loadPhotos();
      lastSampleWiring = picked;
      if (mounted) Navigator.pop(context, samplePhotos);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('샘플 사진을 읽지 못했어요. 앱을 다시 실행(재빌드)해 주세요. ($e)'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        centerTitle: true,
        toolbarHeight: AppTitle.toolbarHeight,
        title: AppTitle(
          subtitle: useStepMode
              ? '${currentShot.title} (${photos.length + 1}/${wiringShots.length})'
              : 'Circuit Scan',
          color: Colors.white,
        ),
        actions: [
          // PC 테스트용: 카메라 대신 샘플 배선 사진을 쓴다.
          if (showSampleWiring)
            TextButton.icon(
              onPressed: isCheckingPlacement ? null : pickSample,
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              icon: Icon(Icons.photo_library_outlined),
              label: Text('샘플 사진'),
            ),
        ],
      ),
      body: SafeArea(
        child: useStepMode ? buildStepCamera() : buildScanCamera(),
      ),
    );
  }

  Widget buildScanCamera() {
    return ScanCamera(
      guide: '보드와 빵판을 네모칸에 맞추고 "스캔 시작"을 눌러주세요',
      frames: boardAndBreadboardFrames,
      topLabel: wiringShots.first.direction,
      scanLabels: [for (final shot in wiringShots.skip(1)) shot.direction],
      busy: isCheckingPlacement,
      busyText: '배치 확인 중...',
      onTopPhoto: checkPlacementPhoto,
      onCameraUnavailable: () {
        if (mounted) setState(() => useStepMode = true);
      },
      onDone: (scanned) {
        if (mounted) Navigator.pop(context, scanned);
      },
    );
  }

  /// 카메라를 못 쓸 때: 예전처럼 한 장씩.
  Widget buildStepCamera() {
    final shot = currentShot;
    return GuidedCamera(
      guide: shot.guide,
      label: shot.direction,
      banner: shot.banner,
      bannerIcon: shot.bannerIcon,
      frames: photos.isEmpty ? boardAndBreadboardFrames : wideFrame,
      lastPhoto: photos.isEmpty ? null : photos.last,
      busy: isCheckingPlacement,
      busyText: '배치 확인 중...',
      onPhoto: onPhoto,
    );
  }
}
