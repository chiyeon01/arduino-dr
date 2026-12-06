import 'dart:convert';

import 'package:arduino_checker/models/arduino_file.dart';
import 'package:arduino_checker/models/diagnosis_result.dart';
import 'package:arduino_checker/models/picked_photo.dart';
import 'package:arduino_checker/prompts/placement_check_prompt.dart';
import 'package:arduino_checker/prompts/wiring_diagnosis_prompt.dart';
import 'package:arduino_checker/services/claude_api.dart';
import 'package:arduino_checker/vision/wire_vision.dart';

/// 오류 판단 촬영·진단 단계에서 Claude API를 부르는 도우미.
class WiringDiagnosisAi {
  /// 위에서 찍은 사진이 보드와 빵판이 잘 보이게 찍혔는지 확인한다.
  /// 실패하면 ClaudeApiException을 던진다.
  static Future<PlacementCheckResult> checkPlacement(PickedPhoto photo) async {
    final data = await ClaudeApi.sendForJson(
      placementCheckPrompt,
      buildPlacementCheckMessage(base64Encode(photo.bytes), photo.mediaType),
    );

    return PlacementCheckResult(
      ok: data['ok'] == true,
      boardVisible: data['boardVisible'] != false,
      breadboardVisible: data['breadboardVisible'] != false,
      message: data['message'] is String ? data['message'] as String : '',
    );
  }

  /// 코드와 사진 5장을 진단 Agent에게 보내 왜 동작하지 않는지 찾는다.
  ///
  /// 휴대폰에 전선 분할 모델(assets/models/wire_seg.tflite)이 있으면 먼저 사진마다 전선을 오려내서
  /// 그 그림과 끝점 정보를 함께 보낸다. 모델이 없으면 사진만 보낸다.
  /// 실패하면 ClaudeApiException을 던진다.
  static Future<DiagnosisResult> diagnose(
    String board,
    List<ArduinoFile> files,
    List<PickedPhoto> photos,
  ) async {
    final analyses = await WireVision.analyzeAll(photos);
    final data = await ClaudeApi.sendForJson(
      wiringDiagnosisPrompt,
      buildWiringDiagnosisMessage(
        board,
        files,
        [
          for (final photo in photos)
            DiagnosisPhotoInput(
              base64Image: base64Encode(photo.bytes),
              mediaType: photo.mediaType,
              direction: photo.side,
            ),
        ],
        vision: [
          for (final a in analyses)
            WireVisionInput(
              direction: a.direction,
              summary: a.summary,
              overlayBase64: base64Encode(a.overlayJpeg),
            ),
        ],
      ),
    );

    // 답에 칸이 빠져 있어도 화면이 깨지지 않게 기본값을 넣는다.
    String text(dynamic value) => value is String ? value : '';
    List list(dynamic value) => value is List ? value : [];

    return DiagnosisResult(
      summary: text(data['summary']),
      problems: [
        for (final item in list(data['problems']))
          if (item is Map)
            DiagnosisProblem(
              title: text(item['title']),
              detail: text(item['detail']),
              fix: text(item['fix']),
              photo: text(item['photo']),
              severity: text(item['severity']),
              certain: item['certain'] != false,
            ),
      ],
      wiring: [
        for (final item in list(data['wiring']))
          if (item is Map)
            WireConnection(
              from: text(item['from']),
              to: text(item['to']),
              color: text(item['color']),
            ),
      ],
      checks: [
        for (final item in list(data['checks']))
          if (item is String) item,
      ],
      photoIssues: text(data['photoIssues']),
      correctWiring: [
        for (final item in list(data['correctWiring']))
          if (item is Map)
            CorrectWire(
              part: text(item['part']),
              partPin: text(item['partPin']),
              arduinoPin: text(item['arduinoPin']),
              wireColor: text(item['wireColor']).isEmpty
                  ? 'yellow'
                  : text(item['wireColor']),
              inlinePart: text(item['inlinePart']),
              description: text(item['description']),
            ),
      ],
      wireOverlays: [
        for (final a in analyses)
          WireOverlay(
            direction: a.direction,
            imageBytes: a.overlayJpeg,
            wireCount: a.wires.length,
          ),
      ],
    );
  }
}
