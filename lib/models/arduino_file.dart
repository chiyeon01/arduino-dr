/// 사용자가 불러온 아두이노 스케치 파일 하나.
class ArduinoFile {
  final String name;
  final String content;

  const ArduinoFile({required this.name, required this.content});

  static const List<String> allowedExtensions = ['ino', 'h', 'hpp', 'c', 'cpp'];

  String get extension {
    final dotIndex = name.lastIndexOf('.');
    return dotIndex == -1 ? '' : name.substring(dotIndex + 1).toLowerCase();
  }

  bool get isSketch => extension == 'ino';

  int get lineCount => content.isEmpty ? 0 : '\n'.allMatches(content).length + 1;
}
