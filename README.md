# 🤖 아두이노 닥터 (Arduino Dr.)

> 아두이노 회로가 왜 동작하지 않는지, **사진 5장과 코드만으로** 찾아주는 AI 진단 앱
> 2026 AI 로봇학과 학술제 출품작

아두이노를 처음 배우는 학생이 가장 많이 막히는 곳은 "코드는 맞는 것 같은데 왜 안 되지?"입니다.
아두이노 닥터는 회로를 여러 방향에서 찍은 사진과 스케치(.ino) 파일을 함께 분석해서,
**어느 핀·어느 빵판 줄이 잘못 꽂혔는지**를 문제별로 짚어주고 고치는 방법까지 알려줍니다.

| 촬영·스캔 | AI 분석 중 | 진단 결과 |
|:---:|:---:|:---:|
| <img src="docs/screenshots/01_scan.png" width="240"> | <img src="docs/screenshots/02_analyzing.png" width="240"> | <img src="docs/screenshots/03_result.png" width="240"> |

---

## ✨ 주요 기능

### 1. 아두이노 오류 판단
- **코드 검사**: `.ino` 파일을 올리면 Claude가 컴파일 오류와 문법 문제를 찾아 줄 번호와 함께 알려줍니다.
- **5방향 배선 촬영**: 위에서 1장, 시계 방향 45°/90°, 반시계 방향 45°/90° 총 5장을 찍습니다.
  Face ID 등록처럼 자이로 센서로 회전량을 세서 찍을 타이밍을 자동으로 안내합니다 (`scan_tracker.dart`).
- **배선 진단 Agent**: 코드와 사진 5장을 함께 보내, 코드가 기대하는 배선과 실제 배선의 차이를 찾습니다.
  결과는 "문제 1, 문제 2…" 형태로 펼쳐 볼 수 있고, 올바른 배선도(`wiring_diagram.dart`)도 함께 보여줍니다.

### 2. 센서 사용법
- **센서 검색**: 센서 이름으로 찾아서 구조도·연결 방법·예제 코드·주의할 점을 한눈에 봅니다.
- **사진으로 센서 찾기**: 센서 앞면·뒷면을 찍으면 어떤 센서인지 알아내고 바로 사용법으로 연결합니다.
- 공식 문서(docs.arduino.cc)의 원본 마크다운을 직접 읽어와 근거로 사용합니다 (`page_reader.dart`).

### 3. 온디바이스 전선 분할 (Edge + Cloud 하이브리드)
- 휴대폰 안에서 도는 **YOLO11n-seg TFLite 모델**이 사진에서 전선만 오려내고(누끼),
  마스크 안의 측지 거리로 **전선 양 끝점**을 찾습니다.
- 누끼 그림과 끝점 요약을 사진과 함께 Claude에 보내, "어느 전선이 어디서 어디로 가는지"를 더 정확히 확정합니다.
- 모델 파일이 없거나 웹(Chrome)에서 실행하면 자동으로 사진만 보내는 방식으로 동작합니다.

---

## 🛠 기술 스택

| 구분 | 사용 기술 |
|---|---|
| 앱 | Flutter (Dart SDK ^3.13), Material 3 |
| AI | Claude API (Messages API, 구조화 출력 JSON Schema) |
| 비전 | `tflite_flutter`, Ultralytics YOLO11n-seg → TFLite |
| 기기 | `camera`, `sensors_plus`(자이로), `image_picker`, `file_picker` |
| 기타 | `flutter_dotenv`, `google_fonts`(Noto Sans KR), `url_launcher`, `image` |

---

## 🚀 실행 방법

### 1. 준비물
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (Dart 3.13 이상)
- Android Studio 또는 Xcode (실기기 실행 권장: 카메라·자이로 센서 사용)
- Claude API 키 ([console.anthropic.com](https://console.anthropic.com)에서 발급)

### 2. 설치

```bash
git clone <이 저장소 주소>
cd arduino_checker
flutter pub get
```

### 3. API 키 설정
프로젝트 루트에 `.env` 파일을 만들고 키를 넣습니다. (`.env.example`을 복사해서 쓰면 됩니다)

```bash
cp .env.example .env
```

```env
ANTHROPIC_API_KEY=여기에_발급받은_키
```

> ⚠️ `.env`는 `.gitignore`에 등록되어 있어 깃허브에 올라가지 않습니다. 키를 코드에 직접 쓰지 마세요.
> `.env` 파일이 없으면 빌드 시 에셋을 찾지 못해 오류가 납니다.

### 4. 실행

```bash
flutter run            # 연결된 휴대폰에서 실행
flutter test           # 테스트 실행
```

---

## 📁 프로젝트 구조

```
lib/
├── main.dart                  # 앱 시작, .env 로드, 폰트 미리 받기
├── screens/                   # 화면
│   ├── home_screen.dart           # 홈 (센서 사용법 / 아두이노 오류 판단)
│   ├── error_check_screen.dart    # 코드 파일 올리기 + 문법 검사
│   ├── wiring_capture_screen.dart # 5방향 배선 촬영
│   ├── diagnosis_screen.dart      # AI 진단 결과
│   ├── sensor_guide_screen.dart   # 센서 검색
│   ├── sensor_photo_screen.dart   # 사진으로 센서 찾기
│   ├── sensor_camera_screen.dart  # 센서 앞/뒷면 촬영
│   └── sensor_usage_screen.dart   # 센서 사용법 결과
├── services/                  # Claude API 클라이언트, 문서 읽기
├── prompts/                   # 화면별 시스템 프롬프트와 출력 스키마
├── utils/                     # AI 호출 도우미, 회전 스캔 계산기
├── vision/                    # TFLite 전선 분할 → 끝점 계산 → 누끼 그림
├── models/                    # 데이터 모델 (진단 결과, 센서, 파일 등)
├── widgets/                   # 카메라, 배선도, 3D 버튼, 배경 등 공용 위젯
├── constants/                 # 색, 폰트, 센서 목록
├── debug/                     # PC 테스트용 샘플 배선 사진 연결
└── arduino_example/           # 예제 스케치 (led_button.ino)

assets/
├── models/                    # wire_seg.tflite, labels.txt
└── sample_wiring/             # 테스트용 샘플 배선 사진 6세트 (case0~5)

ml/                            # 전선 분할 모델 학습 노트북과 가이드
tools/                         # 샘플 배선 그림 생성 스크립트
test/                          # 위젯·비전·샘플 배선 테스트
```

---

## 🧪 샘플 배선으로 테스트하기

`assets/sample_wiring/`에는 `led_button.ino` 기준으로 일부러 틀리게 만든 배선 사진 6세트가 들어 있습니다.
(정상, D12에 꽂힘, LED 거꾸로, 버튼 GND 없음, GND 한 칸 밀림, GND 대신 5V)
각 케이스의 정답과 채점 기준은 [SAMPLE_ANSWERS.md](SAMPLE_ANSWERS.md)를 참고하세요.

## 🧠 전선 분할 모델 학습
모델 선택 이유, 라벨링 방법, Colab 학습 절차는 [ml/WIRE_MODEL_GUIDE.md](ml/WIRE_MODEL_GUIDE.md)에 정리되어 있습니다.
학습한 모델을 넣는 방법은 [assets/models/README.md](assets/models/README.md)를 보세요.
