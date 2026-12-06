import 'package:arduino_checker/models/picked_photo.dart';
import 'package:arduino_checker/widgets/guided_camera.dart';
import 'package:arduino_checker/widgets/app_title.dart';
import 'package:flutter/material.dart';

export 'package:arduino_checker/models/picked_photo.dart';

/// 한 번 찍을 때의 안내.
class _ShotStep {
  final String side;

  /// 앱바 제목에 쓰는 영어 이름.
  final String title;
  final String guide;

  const _ShotStep(this.side, this.title, this.guide);
}

/// 센서 앞면과 뒷면을 차례로 찍는 카메라 화면.
///
/// 화면 가운데에 네모칸을 그리고 "네모칸에 센서의 앞면을 찍어주세요" 처럼 안내한다.
/// 두 장을 모두 찍으면 사진 목록(`List<PickedPhoto>`)을 돌려주며 닫히고, 그만두면 null.
/// 카메라를 쓸 수 없는 기기(Windows 등)에서는 같은 안내와 함께 사진 파일을 고르게 한다.
class SensorCameraScreen extends StatefulWidget {
  const SensorCameraScreen({super.key});

  @override
  State<SensorCameraScreen> createState() => _SensorCameraScreenState();
}

class _SensorCameraScreenState extends State<SensorCameraScreen> {
  final steps = [
    _ShotStep('앞면', 'Front', '네모칸에 센서 앞면을 맞춰주세요'),
    _ShotStep('뒷면', 'Back', '네모칸에 센서 뒷면을 맞춰주세요'),
  ];

  final photos = <PickedPhoto>[];

  _ShotStep get currentStep => steps[photos.length];

  void addPhoto(PickedPhoto photo) {
    if (!mounted) return;
    setState(() => photos.add(photo));
    if (photos.length == steps.length) {
      Navigator.pop(context, List<PickedPhoto>.from(photos));
    }
  }

  @override
  Widget build(BuildContext context) {
    final step = photos.length < steps.length ? currentStep : steps.last;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        centerTitle: true,
        toolbarHeight: AppTitle.toolbarHeight,
        title: AppTitle(
          subtitle:
              'Sensor ${step.title} (${photos.length + 1}/${steps.length})',
          color: Colors.white,
        ),
      ),
      body: SafeArea(
        child: GuidedCamera(
          guide: step.guide,
          label: step.side,
          lastPhoto: photos.isEmpty ? null : photos.last,
          onPhoto: addPhoto,
        ),
      ),
    );
  }
}
