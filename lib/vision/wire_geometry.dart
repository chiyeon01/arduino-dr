import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';

/// 마스크 위의 점 하나. (마스크 픽셀 좌표)
class GridPoint {
  final int x;
  final int y;

  const GridPoint(this.x, this.y);

  @override
  bool operator ==(Object other) =>
      other is GridPoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => '($x, $y)';
}

/// 전선 마스크에서 찾은 두 끝점과 전선을 따라간 길이.
class WireEnds {
  final GridPoint a;
  final GridPoint b;

  /// 마스크 안에서만 움직여서 a → b로 가는 가장 짧은 거리(픽셀).
  /// 휘어진 전선이면 직선 거리보다 길다.
  final double pathLength;

  /// 전선 마스크의 픽셀 수.
  final int pixelCount;

  const WireEnds(this.a, this.b, this.pathLength, this.pixelCount);
}

/// 전선 마스크에서 양 끝점을 찾는다.
///
/// 전선은 휘어 있어서 박스의 모서리나 직선 거리로는 끝을 알 수 없다.
/// 그래서 마스크 안에서만 걸어 다니는 거리(측지 거리)로
/// "서로 가장 멀리 떨어진 두 점"을 찾는다. (트리의 지름을 찾는 BFS 두 번과 같은 방법)
///
/// 1. 가장 큰 덩어리 하나만 남긴다. (마스크에 묻은 작은 잡음 제거)
/// 2. 아무 점에서 BFS → 가장 먼 점 A (전선의 한쪽 끝)
/// 3. A에서 BFS → 가장 먼 점 B (반대쪽 끝), 이때의 거리가 전선 길이
///
/// 마스크가 비어 있으면 null.
WireEnds? findWireEnds(Uint8List mask, int width, int height) {
  final component = _largestComponent(mask, width, height);
  if (component == null || component.isEmpty) return null;

  final inside = Uint8List(width * height);
  for (final i in component) {
    inside[i] = 1;
  }

  final first = _farthest(inside, width, height, component.first);
  final second = _farthest(inside, width, height, first.$1);
  return WireEnds(
    GridPoint(first.$1 % width, first.$1 ~/ width),
    GridPoint(second.$1 % width, second.$1 ~/ width),
    second.$2,
    component.length,
  );
}

const _dx = [1, -1, 0, 0, 1, 1, -1, -1];
const _dy = [0, 0, 1, -1, 1, -1, 1, -1];
const _cost = [1.0, 1.0, 1.0, 1.0, math.sqrt2, math.sqrt2, math.sqrt2, math.sqrt2];

List<int>? _largestComponent(Uint8List mask, int width, int height) {
  final seen = Uint8List(width * height);
  List<int>? best;
  for (var start = 0; start < mask.length; start++) {
    if (mask[start] == 0 || seen[start] == 1) continue;
    final component = <int>[];
    final queue = Queue<int>()..add(start);
    seen[start] = 1;
    while (queue.isNotEmpty) {
      final i = queue.removeFirst();
      component.add(i);
      final x = i % width;
      final y = i ~/ width;
      for (var d = 0; d < 8; d++) {
        final nx = x + _dx[d];
        final ny = y + _dy[d];
        if (nx < 0 || ny < 0 || nx >= width || ny >= height) continue;
        final j = ny * width + nx;
        if (mask[j] == 0 || seen[j] == 1) continue;
        seen[j] = 1;
        queue.add(j);
      }
    }
    if (best == null || component.length > best.length) best = component;
  }
  return best;
}

/// [start]에서 마스크 안으로만 걸어서 가장 먼 점과 그 거리.
/// 대각선은 √2로 쳐서 실제 길이에 가깝게 잰다. (작은 격자라 단순 다익스트라로 충분)
(int, double) _farthest(Uint8List inside, int width, int height, int start) {
  final dist = Float64List(width * height)..fillRange(0, width * height, -1);
  final queue = _MinQueue()..push(start, 0);
  dist[start] = 0;
  var far = start;
  var farDist = 0.0;
  while (queue.isNotEmpty) {
    final (i, d) = queue.pop();
    if (d > dist[i]) continue;
    if (d > farDist) {
      farDist = d;
      far = i;
    }
    final x = i % width;
    final y = i ~/ width;
    for (var k = 0; k < 8; k++) {
      final nx = x + _dx[k];
      final ny = y + _dy[k];
      if (nx < 0 || ny < 0 || nx >= width || ny >= height) continue;
      final j = ny * width + nx;
      if (inside[j] == 0) continue;
      final nd = d + _cost[k];
      if (dist[j] < 0 || nd < dist[j]) {
        dist[j] = nd;
        queue.push(j, nd);
      }
    }
  }
  return (far, farDist);
}

/// 작은 이진 힙. (다익스트라용)
class _MinQueue {
  final _items = <int>[];
  final _keys = <double>[];

  bool get isNotEmpty => _items.isNotEmpty;

  void push(int item, double key) {
    _items.add(item);
    _keys.add(key);
    var i = _items.length - 1;
    while (i > 0) {
      final parent = (i - 1) >> 1;
      if (_keys[parent] <= _keys[i]) break;
      _swap(i, parent);
      i = parent;
    }
  }

  (int, double) pop() {
    final top = (_items.first, _keys.first);
    final lastItem = _items.removeLast();
    final lastKey = _keys.removeLast();
    if (_items.isNotEmpty) {
      _items[0] = lastItem;
      _keys[0] = lastKey;
      var i = 0;
      while (true) {
        final l = i * 2 + 1;
        final r = l + 1;
        var smallest = i;
        if (l < _items.length && _keys[l] < _keys[smallest]) smallest = l;
        if (r < _items.length && _keys[r] < _keys[smallest]) smallest = r;
        if (smallest == i) break;
        _swap(i, smallest);
        i = smallest;
      }
    }
    return top;
  }

  void _swap(int a, int b) {
    final ti = _items[a];
    _items[a] = _items[b];
    _items[b] = ti;
    final tk = _keys[a];
    _keys[a] = _keys[b];
    _keys[b] = tk;
  }
}

/// RGB 색을 학생이 아는 전선 색 이름으로 바꾼다.
String wireColorName(int r, int g, int b) {
  final maxC = math.max(r, math.max(g, b)) / 255.0;
  final minC = math.min(r, math.min(g, b)) / 255.0;
  final delta = maxC - minC;
  final value = maxC;
  final saturation = maxC == 0 ? 0.0 : delta / maxC;

  if (value < 0.22) return '검정';
  if (saturation < 0.22) {
    if (value > 0.75) return '흰색';
    return '회색';
  }

  double hue;
  final rf = r / 255.0, gf = g / 255.0, bf = b / 255.0;
  if (maxC == rf) {
    hue = 60 * (((gf - bf) / delta) % 6);
  } else if (maxC == gf) {
    hue = 60 * ((bf - rf) / delta + 2);
  } else {
    hue = 60 * ((rf - gf) / delta + 4);
  }
  if (hue < 0) hue += 360;

  if (hue < 15 || hue >= 340) return value < 0.5 ? '갈색' : '빨강';
  if (hue < 40) return value < 0.6 ? '갈색' : '주황';
  if (hue < 70) return '노랑';
  if (hue < 165) return '초록';
  if (hue < 255) return '파랑';
  if (hue < 300) return '보라';
  return '분홍';
}
