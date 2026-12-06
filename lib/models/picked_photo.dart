import 'dart:typed_data';

/// 찍은 사진 한 장.
class PickedPhoto {
  final Uint8List bytes;

  /// 'image/jpeg', 'image/png' 등.
  final String mediaType;

  /// 사진 이름표. 어느 면이나 어느 방향에서 찍었는지. (예: 앞면, 뒷면, 위에서, 오른쪽 45°)
  final String side;

  const PickedPhoto({
    required this.bytes,
    required this.mediaType,
    this.side = '앞면',
  });
}
