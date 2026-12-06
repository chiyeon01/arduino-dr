import 'dart:convert';

import 'package:arduino_checker/constants/arduino_sensors.dart';
import 'package:arduino_checker/models/arduino_sensor.dart';
import 'package:arduino_checker/prompts/sensor_photo_prompt.dart';
import 'package:arduino_checker/screens/sensor_camera_screen.dart';
import 'package:arduino_checker/services/claude_api.dart';

/// Claude API로 센서 사진(앞면·뒷면)을 보고 어떤 센서인지 알아내는 도우미.
class SensorPhotoAi {
  /// 실패하면 ClaudeApiException을 던진다.
  static Future<SensorPhotoResult> identify(List<PickedPhoto> photos) async {
    final data = await ClaudeApi.sendForJson(
      sensorPhotoPrompt,
      buildSensorPhotoMessage(
        [
          for (final photo in photos)
            SensorPhotoInput(
              base64Image: base64Encode(photo.bytes),
              mediaType: photo.mediaType,
              side: photo.side,
            ),
        ],
        [for (final sensor in arduinoSensors) sensor.name],
      ),
    );

    String text(dynamic value) => value is String ? value : '';
    List<String> texts(dynamic value) => [
          if (value is List)
            for (final item in value)
              if (item is String) item,
        ];

    final matchedName = text(data['matchedSensor']);
    ArduinoSensor? matched;
    for (final sensor in arduinoSensors) {
      if (sensor.name == matchedName) matched = sensor;
    }

    return SensorPhotoResult(
      sensorName: text(data['sensorName']),
      matchedSensor: matched,
      confidence: text(data['confidence']),
      reason: text(data['reason']),
      candidates: texts(data['candidates']),
      pins: texts(data['pins']),
    );
  }

  /// 사진으로 알아낸 결과를 센서 찾기 요청으로 바꾼다.
  /// 목록에 있는 센서면 공식 문서를 함께 읽고, 없으면 이름만으로 사용법을 받는다.
  static SensorRequest toRequest(SensorPhotoResult result) {
    final matched = result.matchedSensor;
    if (matched != null) {
      return SensorRequest(
        name: result.sensorName,
        url: matched.url,
        sensor: matched,
      );
    }
    return SensorRequest(name: result.sensorName, url: '');
  }
}
