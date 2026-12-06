import 'dart:typed_data';

import 'package:arduino_checker/vision/wire_pipeline.dart';

/// dart:ffi가 없는 곳(웹)에서는 TFLite를 쓸 수 없어서 아무것도 하지 않는다.
Future<List<WirePhotoAnalysis>?> runWireModel(
  Uint8List modelBytes,
  List<String> labels,
  List<(Uint8List, String)> photos,
) async =>
    null;
