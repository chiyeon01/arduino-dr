# assets/models — 전선 분할 모델 넣는 곳

이 폴더에 아래 두 파일을 넣으면 앱이 자동으로 온디바이스 전선 분석을 켭니다.

| 파일 | 설명 |
|---|---|
| `wire_seg.tflite` | Colab(`ml/train_wire_seg.ipynb`)에서 학습 후 Drive `ArduinoDr_wire/export/` 에 생긴 파일 |
| `labels.txt` | 같은 폴더에 생긴 클래스 이름 목록 (지금 있는 파일을 덮어쓰세요) |

- 파일을 넣은 뒤 **앱을 다시 빌드**하세요. (`flutter run` 을 멈췄다가 다시 실행. 핫 리로드로는 에셋이 안 바뀌어요)
- `wire_seg.tflite` 가 없으면 지금처럼 사진만 Claude에 보냅니다. 오류는 나지 않아요.
- 웹(Chrome)에서는 TFLite를 쓸 수 없어서 항상 사진만 보냅니다. 휴대폰(안드로이드/iOS)에서 확인하세요.
- 모델 입력은 `[1, 640, 640, 3]`, 출력은 `[1, 4+클래스수+32, 8400]` 과 `[1, 160, 160, 32]` 이어야 합니다.
  (Ultralytics `YOLO11n-seg` 를 `format=tflite` 로 내보내면 그대로 이 모양입니다)

코드 위치: `lib/vision/` (decoder → 끝점 계산 → 누끼 그림 → 진단 프롬프트)
