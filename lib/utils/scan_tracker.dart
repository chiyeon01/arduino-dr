import 'dart:math' as math;

/// 스캔 중 지금 어느 쪽으로 돌려야 하는지.
enum ScanPhase { right, left, done }

/// Face ID 등록처럼 카메라를 좌우로 돌리며 찍을 때, 얼마나 돌렸는지 세는 계산기.
///
/// 자이로 센서가 알려주는 회전량(도)을 [addRotation]으로 넣으면
/// 0~100% 진행률([progress])과 지금 찍어야 할 사진([needsCapture])을 알려준다.
///
/// - 0~50%: 오른쪽(시계 방향)으로 [targetDegrees]만큼 돌린다.
/// - 50~100%: 가운데를 지나 왼쪽(반시계 방향)으로 [targetDegrees]만큼 돌린다.
/// - 25%, 50%, 75%, 100%가 될 때마다 사진을 한 장씩 찍는다. ([shotCount]장)
///
/// 휴대폰을 어떻게 쥐었는지에 따라 좌우 회전이 y축으로도, z축으로도 잡힐 수 있어서
/// 두 축을 함께 보고, 오른쪽 단계가 끝날 때 더 많이 돈 축과 방향을 "오른쪽"으로 정한다.
class ScanTracker {
  /// 한쪽 끝까지 돌릴 각도.
  final double targetDegrees;

  /// 스캔하며 찍을 사진 수. 앞의 절반은 오른쪽, 뒤의 절반은 왼쪽.
  final int shotCount;

  ScanTracker({this.targetDegrees = 50, this.shotCount = 4})
      : assert(shotCount >= 2 && shotCount.isEven);

  // 처음 자리(0°)에서부터 돌린 각도. [0]=y축, [1]=z축
  final _angle = [0.0, 0.0];
  // 오른쪽 단계에서 각 축이 가장 많이 돌았을 때의 각도 (부호 포함)
  final _peak = [0.0, 0.0];

  double _rightAmount = 0;
  double _leftAmount = 0;
  int? _axis;
  double _sign = 1;

  /// 지금까지 찍은 스캔 사진 수.
  int captured = 0;

  /// 한 장을 찍을 때마다 올라가는 진행률. (사진 4장이면 0.25)
  double get step => 1 / shotCount;

  ScanPhase get phase {
    if (captured >= shotCount) return ScanPhase.done;
    if (captured < shotCount ~/ 2) return ScanPhase.right;
    return ScanPhase.left;
  }

  /// 센서에서 잰 그대로의 진행률. (사진을 다 못 찍었어도 앞서갈 수 있다)
  double get _rawProgress {
    final right = (_rightAmount / targetDegrees).clamp(0.0, 1.0);
    if (phase == ScanPhase.right) return right * 0.5;
    final left = (_leftAmount / targetDegrees).clamp(0.0, 1.0);
    return 0.5 + left * 0.5;
  }

  /// 화면에 보여줄 진행률 0.0~1.0.
  /// 다음 사진을 찍기 전에는 그 사진 자리를 넘어가지 않는다.
  double get progress {
    if (phase == ScanPhase.done) return 1;
    return math.min(_rawProgress, (captured + 1) * step);
  }

  /// 다음 사진 자리에 닿았으면 true. 찍은 뒤 [markCaptured]를 부른다.
  bool get needsCapture =>
      phase != ScanPhase.done && _rawProgress >= (captured + 1) * step - 1e-9;

  /// 왼쪽 단계인데 아직 오른쪽에 있으면 true. ("가운데를 지나 왼쪽으로" 안내에 쓴다)
  bool get stillOnRightSide =>
      phase == ScanPhase.left && _currentLeftAngle < -5;

  double get _currentLeftAngle =>
      _axis == null ? 0 : -_sign * _angle[_axis!];

  /// 자이로 센서의 y축, z축 회전량(도)을 더한다.
  void addRotation(double dy, double dz) {
    _angle[0] += dy;
    _angle[1] += dz;

    switch (phase) {
      case ScanPhase.right:
        for (var i = 0; i < 2; i++) {
          if (_angle[i].abs() > _peak[i].abs()) _peak[i] = _angle[i];
        }
        _rightAmount = math.max(_peak[0].abs(), _peak[1].abs());
      case ScanPhase.left:
        _leftAmount = math.max(_leftAmount, _currentLeftAngle);
      case ScanPhase.done:
        break;
    }
  }

  /// 센서가 없는 기기(에뮬레이터 등)에서는 시간이 지나는 만큼 돌린 것으로 친다.
  void addSimulated(double degrees) {
    switch (phase) {
      case ScanPhase.right:
        _rightAmount += degrees;
      case ScanPhase.left:
        _axis ??= 0;
        _leftAmount += degrees;
      case ScanPhase.done:
        break;
    }
  }

  /// 사진 한 장을 찍었다.
  void markCaptured() {
    if (phase == ScanPhase.done) return;
    captured++;
    // 오른쪽 단계가 끝나면, 더 많이 돈 축과 그 방향을 "오른쪽"으로 정한다.
    if (captured == shotCount ~/ 2 && _axis == null) {
      final axis = _peak[1].abs() > _peak[0].abs() ? 1 : 0;
      _axis = axis;
      _sign = _peak[axis] < 0 ? -1 : 1;
    }
  }

  /// 처음부터 다시.
  void reset() {
    _angle[0] = _angle[1] = 0;
    _peak[0] = _peak[1] = 0;
    _rightAmount = _leftAmount = 0;
    _axis = null;
    _sign = 1;
    captured = 0;
  }
}
