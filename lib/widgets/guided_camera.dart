import 'package:arduino_checker/constants/fonts.dart';
import 'package:arduino_checker/constants/colors.dart';
import 'package:arduino_checker/models/picked_photo.dart';
import 'package:arduino_checker/widgets/menu_button.dart';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

/// 카메라 화면 위에 그릴 네모칸 하나.
class GuideFrame {
  final Rect rect;

  /// 네모칸 안에 쓸 이름. (예: 아두이노 보드) 없으면 빈 문자열.
  final String label;

  const GuideFrame(this.rect, {this.label = ''});

  /// 화면 가운데의 정사각형 네모칸 하나.
  static List<GuideFrame> centerSquare(Size size) {
    final side = size.shortestSide * 0.72;
    return [
      GuideFrame(Rect.fromCenter(
        center: Offset(size.width / 2, size.height / 2 + 20),
        width: side,
        height: side,
      )),
    ];
  }
}

/// 뒷면 카메라를 켠다. 카메라를 쓸 수 없는 기기(Windows 등)이거나 켜지 못하면 null.
Future<CameraController?> startBackCamera() async {
  // camera 패키지는 안드로이드, iOS, 웹만 지원한다. PC에서는 바로 null.
  final isSupported = kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
  if (!isSupported) return null;

  try {
    // 카메라가 대답하지 않을 때 화면이 멈추지 않도록 시간 제한을 둔다.
    final cameras = await availableCameras().timeout(Duration(seconds: 5));
    if (cameras.isEmpty) throw CameraException('none', '카메라가 없어요');
    // 뒷면 카메라를 먼저 쓴다.
    final camera = cameras.firstWhere(
      (camera) => camera.lensDirection == CameraLensDirection.back,
      orElse: () => cameras.first,
    );
    final controller = CameraController(
      camera,
      ResolutionPreset.high,
      enableAudio: false,
    );
    await controller.initialize();
    return controller;
  } catch (e) {
    debugPrint('카메라를 켜지 못함: $e');
    return null;
  }
}

/// 카메라 미리보기를 화면에 꽉 차게 보여준다.
class FullCameraPreview extends StatelessWidget {
  final CameraController controller;

  const FullCameraPreview({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: controller.value.previewSize?.height ?? 300,
          height: controller.value.previewSize?.width ?? 400,
          child: CameraPreview(controller),
        ),
      ),
    );
  }
}

/// 안내 문구와 네모칸이 있는 카메라.
///
/// 카메라 화면 위에 [frames]로 네모칸을 그리고, 바깥은 어둡게 덮는다.
/// 위쪽에는 [guide] 문구를, 그 아래에는 [banner](예: "카메라를 시계 방향으로 돌리세요")를 보여준다.
/// 셔터를 누르면 [label] 이름표를 단 사진을 [onPhoto]로 넘긴다.
/// 카메라를 쓸 수 없는 기기(Windows 등)에서는 같은 안내와 함께 사진 파일을 고르게 한다.
class GuidedCamera extends StatefulWidget {
  final String guide;
  final String label;
  final List<GuideFrame> Function(Size size) frames;
  final ValueChanged<PickedPhoto> onPhoto;

  /// 문구 아래에 크게 보여줄 안내. 없으면 null.
  final String? banner;
  final IconData? bannerIcon;

  /// true면 셔터를 막고 [busyText]를 보여준다. (예: AI가 사진을 확인하는 중)
  final bool busy;
  final String busyText;

  /// 왼쪽 아래에 작게 보여줄, 마지막으로 찍은 사진.
  final PickedPhoto? lastPhoto;

  const GuidedCamera({
    super.key,
    required this.guide,
    required this.label,
    required this.onPhoto,
    this.frames = GuideFrame.centerSquare,
    this.banner,
    this.bannerIcon,
    this.busy = false,
    this.busyText = '',
    this.lastPhoto,
  });

  @override
  State<GuidedCamera> createState() => _GuidedCameraState();
}

class _GuidedCameraState extends State<GuidedCamera> {
  CameraController? controller;
  bool isStarting = true;
  bool isTaking = false;

  /// 카메라를 못 쓰면 true. 이때는 사진 파일을 고른다.
  bool useFilePicker = false;

  @override
  void initState() {
    super.initState();
    startCamera();
  }

  @override
  void dispose() {
    controller?.dispose();
    super.dispose();
  }

  Future<void> startCamera() async {
    final newController = await startBackCamera();
    if (!mounted) {
      newController?.dispose();
      return;
    }
    setState(() {
      controller = newController;
      useFilePicker = newController == null;
      isStarting = false;
    });
  }

  Future<void> takePicture() async {
    final camera = controller;
    if (camera == null || isTaking || widget.busy) return;

    setState(() => isTaking = true);
    try {
      final file = await camera.takePicture();
      final bytes = await file.readAsBytes();
      widget.onPhoto(PickedPhoto(
        bytes: bytes,
        mediaType: 'image/jpeg',
        side: widget.label,
      ));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('사진을 찍지 못했어요. 다시 눌러주세요.')),
        );
      }
    } finally {
      if (mounted) setState(() => isTaking = false);
    }
  }

  /// 카메라를 못 쓸 때: 사진 파일을 고른다.
  Future<void> pickFile() async {
    if (widget.busy) return;
    final picker = ImagePicker();
    final source = picker.supportsImageSource(ImageSource.camera)
        ? ImageSource.camera
        : ImageSource.gallery;
    final file = await picker.pickImage(
      source: source,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
    );
    if (file == null) return;

    final bytes = await file.readAsBytes();
    final name = file.name.toLowerCase();
    var mediaType = file.mimeType ?? 'image/jpeg';
    if (name.endsWith('.png')) mediaType = 'image/png';
    if (name.endsWith('.webp')) mediaType = 'image/webp';
    widget.onPhoto(PickedPhoto(
      bytes: bytes,
      mediaType: mediaType,
      side: widget.label,
    ));
  }

  @override
  Widget build(BuildContext context) {
    if (isStarting) {
      return Center(child: CircularProgressIndicator(color: Colors.white));
    }

    final camera = controller;
    return Column(
      children: [
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (useFilePicker || camera == null)
                Container(color: Color(0xFF1A1A1A))
              else
                FullCameraPreview(controller: camera),
              LayoutBuilder(
                builder: (context, constraints) {
                  final frames = widget.frames(constraints.biggest);
                  return Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: GuideFramePainter(frames: frames),
                        ),
                      ),
                      for (final frame in frames)
                        if (frame.label.isNotEmpty)
                          Positioned.fromRect(
                            rect: frame.rect,
                            child: Center(
                              child: Text(
                                frame.label,
                                style: appText(
                                  color: Colors.white70,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                    ],
                  );
                },
              ),
              Positioned(
                left: 16,
                right: 16,
                top: 16,
                child: Column(
                  children: [
                    GuideText(text: widget.guide),
                    if (widget.banner != null) ...[
                      SizedBox(height: 10),
                      GuideBanner(
                        text: widget.banner!,
                        icon: widget.bannerIcon ?? Icons.info_outline,
                      ),
                    ],
                  ],
                ),
              ),
              if (widget.busy)
                Container(
                  color: Colors.black54,
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: Colors.white),
                      SizedBox(height: 14),
                      Text(
                        widget.busyText,
                        style: appText(color: Colors.white, fontSize: 16),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        buildBottomBar(),
      ],
    );
  }

  Widget buildBottomBar() {
    final last = widget.lastPhoto;

    return Container(
      color: Colors.black,
      padding: EdgeInsets.fromLTRB(24, 16, 24, 20),
      child: useFilePicker
          ? MenuButton(
              label: '${widget.label} 사진 고르기',
              description: '카메라가 없어 파일로 골라요',
              icon: Icons.photo_library_outlined,
              isPrimary: true,
              onPressed: pickFile,
            )
          : Row(
              children: [
                SizedBox(
                  width: 64,
                  child: last == null
                      ? null
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.memory(
                                last.bytes,
                                width: 52,
                                height: 52,
                                fit: BoxFit.cover,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              last.side,
                              style: appText(
                                  color: Colors.white70, fontSize: 11),
                            ),
                          ],
                        ),
                ),
                Expanded(
                  child: Center(
                    child: GestureDetector(
                      onTap: takePicture,
                      child: Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 4),
                        ),
                        padding: EdgeInsets.all(5),
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isTaking || widget.busy
                                ? Colors.white54
                                : mainColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 64),
              ],
            ),
    );
  }
}

/// 화면 위쪽의 안내 문구.
class GuideText extends StatelessWidget {
  final String text;

  const GuideText({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: appText(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// 문구 아래의 눈에 띄는 안내. (예: 카메라를 시계 방향으로 돌리세요)
class GuideBanner extends StatelessWidget {
  final String text;
  final IconData icon;

  const GuideBanner({super.key, required this.text, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: mainColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 26),
          SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              style: appText(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 네모칸들만 밝게 두고 나머지는 어둡게 덮는다. 네모칸 모서리에는 흰 꺾쇠를 그린다.
class GuideFramePainter extends CustomPainter {
  final List<GuideFrame> frames;

  GuideFramePainter({required this.frames});

  @override
  void paint(Canvas canvas, Size size) {
    // 바깥을 어둡게
    final mask = Path()..addRect(Offset.zero & size);
    for (final frame in frames) {
      mask.addRRect(RRect.fromRectAndRadius(frame.rect, Radius.circular(18)));
    }
    mask.fillType = PathFillType.evenOdd;
    canvas.drawPath(mask, Paint()..color = Colors.black.withValues(alpha: 0.5));

    for (final frame in frames) {
      final rect = frame.rect;
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(18)),
        Paint()
          ..color = Colors.white54
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );

      // 모서리 꺾쇠
      final corner = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round;
      final length = (rect.shortestSide * 0.18).clamp(14.0, 30.0);
      final points = [
        [rect.topLeft, Offset(1, 0), Offset(0, 1)],
        [rect.topRight, Offset(-1, 0), Offset(0, 1)],
        [rect.bottomLeft, Offset(1, 0), Offset(0, -1)],
        [rect.bottomRight, Offset(-1, 0), Offset(0, -1)],
      ];
      for (final point in points) {
        final origin = point[0];
        canvas.drawLine(origin, origin + point[1] * length, corner);
        canvas.drawLine(origin, origin + point[2] * length, corner);
      }
    }
  }

  @override
  bool shouldRepaint(GuideFramePainter oldDelegate) =>
      oldDelegate.frames != frames;
}
