import 'package:arduino_checker/constants/fonts.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:arduino_checker/constants/colors.dart';
import 'package:arduino_checker/models/picked_photo.dart';
import 'package:arduino_checker/utils/scan_tracker.dart';
import 'package:arduino_checker/widgets/guided_camera.dart';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sensors_plus/sensors_plus.dart';

/// 스캔 화면의 단계.
enum ScanMode { align, scanning, finished }

/// 아이폰 Face ID 등록처럼 카메라를 좌우로 돌리며 자동으로 사진을 찍는 카메라.
///
/// 1) 정렬: [frames] 네모칸에 맞춰 놓고 "스캔 시작"을 누르면 위에서 한 장([topLabel])을 찍어
///    [onTopPhoto]로 넘긴다. true가 돌아오면 스캔을 시작한다. (예: AI 배치 확인을 통과)
/// 2) 스캔: 원 둘레의 눈금과 %로 진행률을 보여준다. 오른쪽으로 돌려 50%, 왼쪽으로 돌려 100%.
///    25%마다 [scanLabels] 이름표를 단 사진을 저절로 한 장씩 찍는다.
/// 3) 다 찍으면 위에서 찍은 사진까지 모두 [onDone]으로 넘긴다.
///
/// 카메라를 켜지 못하면 [onCameraUnavailable]을 부른다. (한 장씩 사진을 고르는 방식으로 바꾸면 된다)
/// 자이로 센서가 없는 기기에서는 시간이 지나는 만큼 진행한다.
class ScanCamera extends StatefulWidget {
  final String guide;
  final List<GuideFrame> Function(Size size) frames;
  final String topLabel;
  final List<String> scanLabels;
  final Future<bool> Function(PickedPhoto photo) onTopPhoto;
  final ValueChanged<List<PickedPhoto>> onDone;
  final VoidCallback onCameraUnavailable;

  /// true면 화면을 막고 [busyText]를 보여준다.
  final bool busy;
  final String busyText;

  /// 한쪽으로 돌릴 각도.
  final double targetDegrees;

  /// 자이로 센서 스트림. 테스트에서 바꿔 끼운다.
  final Stream<GyroscopeEvent> Function()? gyroscope;

  const ScanCamera({
    super.key,
    required this.guide,
    required this.frames,
    required this.topLabel,
    required this.scanLabels,
    required this.onTopPhoto,
    required this.onDone,
    required this.onCameraUnavailable,
    this.busy = false,
    this.busyText = '',
    this.targetDegrees = 50,
    this.gyroscope,
  });

  @override
  State<ScanCamera> createState() => _ScanCameraState();
}

class _ScanCameraState extends State<ScanCamera>
    with SingleTickerProviderStateMixin {
  CameraController? controller;
  bool isStarting = true;
  bool isTaking = false;
  ScanMode mode = ScanMode.align;

  late ScanTracker tracker;
  final photos = <PickedPhoto>[];

  StreamSubscription<GyroscopeEvent>? gyroSubscription;
  DateTime? lastGyroTime;
  bool gotGyro = false;

  /// 센서가 없어 시간으로 진행하는 중이면 true.
  bool isSimulated = false;
  Timer? fallbackTimer;
  Timer? simulateTimer;

  /// 사진을 찍는 순간 화면이 잠깐 하얘진다.
  bool flash = false;

  late final AnimationController arrowAnimation = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 900),
  )..repeat();

  @override
  void initState() {
    super.initState();
    tracker = ScanTracker(
      targetDegrees: widget.targetDegrees,
      shotCount: widget.scanLabels.length,
    );
    startCamera();
  }

  @override
  void dispose() {
    stopSensors();
    arrowAnimation.dispose();
    controller?.dispose();
    super.dispose();
  }

  Future<void> startCamera() async {
    final newController = await startBackCamera();
    if (!mounted) {
      newController?.dispose();
      return;
    }
    if (newController == null) {
      widget.onCameraUnavailable();
      return;
    }
    setState(() {
      controller = newController;
      isStarting = false;
    });
  }

  /// "스캔 시작": 위에서 한 장 찍고, 괜찮으면 스캔을 시작한다.
  Future<void> onStartPressed() async {
    if (isTaking || widget.busy || mode != ScanMode.align) return;
    final top = await capture(widget.topLabel);
    if (top == null || !mounted) return;

    final ok = await widget.onTopPhoto(top);
    if (!ok || !mounted) return;

    setState(() {
      photos
        ..clear()
        ..add(top);
      tracker.reset();
      mode = ScanMode.scanning;
    });
    startSensors();
  }

  void startSensors() {
    stopSensors();
    gotGyro = false;
    isSimulated = false;
    lastGyroTime = null;
    try {
      final stream = widget.gyroscope?.call() ??
          gyroscopeEventStream(samplingPeriod: SensorInterval.gameInterval);
      gyroSubscription = stream.listen(
        onGyro,
        onError: (_) => startSimulation(),
        cancelOnError: true,
      );
    } catch (_) {
      startSimulation();
      return;
    }
    // 잠깐 기다려도 센서 값이 안 오면 시간으로 진행한다.
    fallbackTimer = Timer(Duration(milliseconds: 1500), () {
      if (!gotGyro) startSimulation();
    });
  }

  void stopSensors() {
    gyroSubscription?.cancel();
    gyroSubscription = null;
    fallbackTimer?.cancel();
    simulateTimer?.cancel();
  }

  void onGyro(GyroscopeEvent event) {
    if (mode != ScanMode.scanning || isSimulated) return;
    gotGyro = true;
    final now = event.timestamp;
    final last = lastGyroTime;
    lastGyroTime = now;
    if (last == null) return;

    final seconds = now.difference(last).inMicroseconds / 1e6;
    // 앱이 잠깐 멈췄다 돌아온 경우 등 이상한 간격은 버린다.
    if (seconds <= 0 || seconds > 0.5) return;
    const toDegrees = 180 / math.pi;
    tracker.addRotation(
      event.y * seconds * toDegrees,
      event.z * seconds * toDegrees,
    );
    setState(() {});
    captureIfNeeded();
  }

  void startSimulation() {
    if (!mounted || mode != ScanMode.scanning || isSimulated) return;
    gyroSubscription?.cancel();
    setState(() => isSimulated = true);
    // 한쪽(targetDegrees)을 약 4초에 돈 것으로 친다.
    final perTick = widget.targetDegrees / 4 * 0.05;
    simulateTimer = Timer.periodic(Duration(milliseconds: 50), (_) {
      if (!mounted || mode != ScanMode.scanning) return;
      if (!isTaking) tracker.addSimulated(perTick);
      setState(() {});
      captureIfNeeded();
    });
  }

  Future<void> captureIfNeeded() async {
    if (!tracker.needsCapture || isTaking || mode != ScanMode.scanning) return;
    final label = widget.scanLabels[tracker.captured];
    final photo = await capture(label);
    if (photo == null || !mounted || mode != ScanMode.scanning) return;

    HapticFeedback.lightImpact();
    setState(() {
      photos.add(photo);
      tracker.markCaptured();
    });

    if (tracker.phase == ScanPhase.done) {
      stopSensors();
      setState(() => mode = ScanMode.finished);
      // 100%와 완료 표시를 잠깐 보여주고 넘긴다.
      await Future.delayed(Duration(milliseconds: 900));
      if (mounted) widget.onDone(List<PickedPhoto>.from(photos));
    }
  }

  /// 사진 한 장을 찍는다. 실패하면 null.
  Future<PickedPhoto?> capture(String label) async {
    final camera = controller;
    if (camera == null || isTaking) return null;
    setState(() {
      isTaking = true;
      flash = true;
    });
    Future.delayed(Duration(milliseconds: 120), () {
      if (mounted) setState(() => flash = false);
    });
    try {
      final file = await camera.takePicture();
      final bytes = await file.readAsBytes();
      return PickedPhoto(bytes: bytes, mediaType: 'image/jpeg', side: label);
    } catch (e) {
      debugPrint('사진을 찍지 못함: $e');
      if (mounted && mode == ScanMode.align) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('사진을 찍지 못했어요. 다시 눌러주세요.')),
        );
      }
      return null;
    } finally {
      if (mounted) setState(() => isTaking = false);
    }
  }

  /// 스캔을 그만두고 처음(정렬)으로 돌아간다.
  void restart() {
    stopSensors();
    setState(() {
      photos.clear();
      tracker.reset();
      isSimulated = false;
      mode = ScanMode.align;
    });
  }

  @override
  Widget build(BuildContext context) {
    final camera = controller;
    if (isStarting || camera == null) {
      return Center(child: CircularProgressIndicator(color: Colors.white));
    }

    return Column(
      children: [
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              FullCameraPreview(controller: camera),
              if (mode == ScanMode.align)
                buildAlignOverlay()
              else
                ScanRingOverlay(
                  progress: tracker.progress,
                  phase: tracker.phase,
                  stillOnRightSide: tracker.stillOnRightSide,
                  isSimulated: isSimulated,
                  arrowAnimation: arrowAnimation,
                ),
              IgnorePointer(
                child: AnimatedOpacity(
                  opacity: flash ? 0.55 : 0,
                  duration: Duration(milliseconds: 90),
                  child: Container(color: Colors.white),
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
        mode == ScanMode.align ? buildStartBar() : buildScanBar(),
      ],
    );
  }

  Widget buildAlignOverlay() {
    return Stack(
      children: [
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
          child: GuideText(text: widget.guide),
        ),
      ],
    );
  }

  /// 정렬 단계 아래쪽: 스캔 시작 버튼.
  Widget buildStartBar() {
    final disabled = isTaking || widget.busy;
    return Container(
      color: Colors.black,
      padding: EdgeInsets.fromLTRB(24, 14, 24, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: onStartPressed,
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
                  color: disabled ? Colors.white54 : mainColor,
                ),
                child: Icon(Icons.threesixty_rounded,
                    color: Colors.white, size: 34),
              ),
            ),
          ),
          SizedBox(height: 8),
          Text(
            '스캔 시작',
            style: appText(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  /// 스캔 단계 아래쪽: 찍힌 사진들과 다시 하기 버튼.
  Widget buildScanBar() {
    final labels = [widget.topLabel, ...widget.scanLabels];
    return Container(
      color: Colors.black,
      padding: EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Row(
        children: [
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (var i = 0; i < labels.length; i++)
                  _ShotThumb(
                    label: labels[i],
                    photo: i < photos.length ? photos[i] : null,
                  ),
              ],
            ),
          ),
          if (mode == ScanMode.scanning)
            IconButton(
              tooltip: '처음부터 다시',
              onPressed: restart,
              icon: Icon(Icons.refresh_rounded, color: Colors.white70),
            ),
        ],
      ),
    );
  }
}

/// 아래쪽에 보여줄 사진 칸 하나. 아직 안 찍었으면 빈 칸.
class _ShotThumb extends StatelessWidget {
  final String label;
  final PickedPhoto? photo;

  const _ShotThumb({required this.label, this.photo});

  @override
  Widget build(BuildContext context) {
    final photo = this.photo;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: photo == null ? Colors.white24 : mainColor,
              width: 2,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: photo == null
              ? null
              : Image.memory(photo.bytes, fit: BoxFit.cover),
        ),
        SizedBox(height: 4),
        Text(
          label,
          style: appText(
            color: photo == null ? Colors.white38 : Colors.white,
            fontSize: 10,
          ),
        ),
      ],
    );
  }
}

/// 스캔 중 화면: 가운데 원, 원 둘레의 눈금, 좌우 화살표, 진행률(%).
class ScanRingOverlay extends StatelessWidget {
  final double progress;
  final ScanPhase phase;
  final bool stillOnRightSide;
  final bool isSimulated;
  final Animation<double> arrowAnimation;

  const ScanRingOverlay({
    super.key,
    required this.progress,
    required this.phase,
    required this.arrowAnimation,
    this.stillOnRightSide = false,
    this.isSimulated = false,
  });

  /// 위쪽 안내 문구와 아이콘.
  (String, IconData) get banner => switch (phase) {
        ScanPhase.right => ('오른쪽으로 천천히 돌리세요', Icons.arrow_forward_rounded),
        ScanPhase.left when stillOnRightSide => (
            '가운데를 지나 왼쪽으로 돌리세요',
            Icons.arrow_back_rounded
          ),
        ScanPhase.left => ('왼쪽으로 천천히 돌리세요', Icons.arrow_back_rounded),
        ScanPhase.done => ('스캔 완료!', Icons.check_circle_rounded),
      };

  @override
  Widget build(BuildContext context) {
    final percent = (progress * 100).round();
    final (bannerText, bannerIcon) = banner;

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final ring = scanRingRect(size);
        final center = ring.center;
        final radius = ring.width / 2;

        return Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: ScanRingPainter(
                  center: center,
                  radius: radius,
                  progress: progress,
                  phase: phase,
                ),
              ),
            ),
            // 돌릴 쪽을 가리키는 움직이는 화살표
            if (phase != ScanPhase.done)
              AnimatedBuilder(
                animation: arrowAnimation,
                builder: (context, _) {
                  final toRight = phase == ScanPhase.right;
                  final t = arrowAnimation.value;
                  final dx = (radius + 44 + t * 10) * (toRight ? 1 : -1);
                  return Positioned(
                    left: center.dx + dx - 22,
                    top: center.dy - 22,
                    child: Opacity(
                      opacity: (1 - t).clamp(0.2, 1.0),
                      child: Icon(
                        toRight
                            ? Icons.chevron_right_rounded
                            : Icons.chevron_left_rounded,
                        color: Colors.white,
                        size: 44,
                      ),
                    ),
                  );
                },
              ),
            Positioned(
              left: 0,
              right: 0,
              top: center.dy + radius + 36,
              child: Column(
                children: [
                  Text(
                    '$percent%',
                    style: appText(
                      color: Colors.white,
                      fontSize: 40,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (isSimulated)
                    Text(
                      '움직임 센서가 없어 자동 진행 중',
                      style: appText(color: Colors.white60, fontSize: 12),
                    ),
                ],
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              top: 16,
              child: Column(
                children: [
                  GuideText(text: '보드와 빵판이 원 안에 보이게 천천히 돌려주세요'),
                  SizedBox(height: 10),
                  GuideBanner(text: bannerText, icon: bannerIcon),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// 스캔 원이 놓일 자리. 위쪽 안내 문구와 아래쪽 % 글자 자리를 비워둔다.
Rect scanRingRect(Size size) {
  const top = 150.0;
  const bottom = 110.0;
  final available = math.max(size.height - top - bottom, 120.0);
  final radius = math.min(size.width * 0.32, available / 2 - 30);
  final center = Offset(size.width / 2, top + available / 2);
  return Rect.fromCircle(center: center, radius: math.max(radius, 40));
}

/// Face ID처럼 원 바깥은 어둡게, 원 둘레에는 눈금을 그린다.
/// 오른쪽 반원은 0~50%, 왼쪽 반원은 50~100%에 맞춰 위에서부터 아래로 채워진다.
class ScanRingPainter extends CustomPainter {
  final Offset center;
  final double radius;
  final double progress;
  final ScanPhase phase;

  static const tickCount = 72;

  ScanRingPainter({
    required this.center,
    required this.radius,
    required this.progress,
    required this.phase,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final mask = Path()
      ..addRect(Offset.zero & size)
      ..addOval(Rect.fromCircle(center: center, radius: radius))
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(mask, Paint()..color = Colors.black.withValues(alpha: 0.55));

    final done = phase == ScanPhase.done;
    final rightFill = (progress / 0.5).clamp(0.0, 1.0);
    final leftFill = ((progress - 0.5) / 0.5).clamp(0.0, 1.0);
    final filledColor = done ? Color(0xFF34C759) : mainColor;

    for (var i = 0; i < tickCount; i++) {
      // 0 = 12시, 시계 방향으로 돈다.
      final fraction = i / tickCount;
      final isRight = fraction <= 0.5;
      // 12시에서 6시까지 얼마나 내려왔는지 (0~1)
      final along = isRight ? fraction * 2 : (1 - fraction) * 2;
      final filled = isRight
          ? along <= rightFill && rightFill > 0
          : along <= leftFill && leftFill > 0;
      final isActiveSide = (isRight && phase == ScanPhase.right) ||
          (!isRight && phase == ScanPhase.left);

      final angle = -math.pi / 2 + fraction * 2 * math.pi;
      final direction = Offset(math.cos(angle), math.sin(angle));
      final length = filled ? 20.0 : 11.0;
      final start = center + direction * (radius + 8);
      final end = center + direction * (radius + 8 + length);

      canvas.drawLine(
        start,
        end,
        Paint()
          ..color = filled
              ? filledColor
              : (isActiveSide ? Colors.white70 : Colors.white30)
          ..strokeWidth = 3.5
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(ScanRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.phase != phase ||
      oldDelegate.center != center ||
      oldDelegate.radius != radius;
}
