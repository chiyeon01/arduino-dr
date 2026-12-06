# 아두이노 닥터 (Arduino Dr.)

2026 AI 로봇학과 학술제 출품작입니다.

아두이노 회로를 여러 방향에서 찍은 사진과 스케치(.ino) 파일을 함께 분석해서, 회로가 왜 동작하지 않는지 찾아주는 Flutter 앱입니다.
어느 핀이나 빵판 줄이 잘못 꽂혔는지 문제별로 보여주고 고치는 방법을 알려줍니다.

| 촬영 | 분석 중 | 진단 결과 |
|:---:|:---:|:---:|
| <img src="docs/screenshots/01_scan.png" width="240"> | <img src="docs/screenshots/02_analyzing.png" width="240"> | <img src="docs/screenshots/03_result.png" width="240"> |

## 기능

### 아두이노 오류 판단
- 코드 검사: .ino 파일을 올리면 컴파일 오류와 문법 문제를 줄 번호와 함께 보여줍니다.
- 배선 촬영: 위에서 1장, 시계 방향 45°/90°, 반시계 방향 45°/90°로 총 5장을 찍습니다. 자이로 센서로 회전한 각도를 계산해서 찍을 때를 안내합니다. (`scan_tracker.dart`)
- 배선 진단: 코드와 사진 5장을 Claude API로 보내 코드에 맞는 배선과 실제 배선의 차이를 찾습니다. 결과는 문제별로 펼쳐 볼 수 있고, 올바른 배선도도 같이 보여줍니다.

### 센서 사용법
- 센서 이름으로 검색하면 구조도, 연결 방법, 예제 코드, 주의할 점을 보여줍니다.
- 센서 앞면과 뒷면을 찍으면 어떤 센서인지 찾아서 사용법 화면으로 넘어갑니다.
- docs.arduino.cc 공식 문서의 원본 마크다운을 읽어서 참고합니다. (`page_reader.dart`)

### 전선 분할 모델
- 휴대폰에서 YOLO11n-seg TFLite 모델로 사진 속 전선 영역을 따로 잘라내고, 마스크 안에서 측지 거리를 계산해 전선 양 끝점을 찾습니다.
- 잘라낸 전선 그림과 끝점 정보를 사진과 함께 보내서 전선 연결을 더 정확하게 판단하도록 했습니다.
- 모델 파일이 없거나 웹에서 실행하면 사진만 보냅니다.

## 사용 기술

- Flutter (Dart SDK ^3.13)
- Claude API
- tflite_flutter, YOLO11n-seg
- camera, sensors_plus, image_picker, file_picker
- flutter_dotenv, google_fonts, url_launcher, image

## 실행 방법

준비물
- Flutter SDK (Dart 3.13 이상)
- Android Studio 또는 Xcode (카메라와 자이로 센서를 쓰기 때문에 실제 기기에서 실행하는 것을 권장)
- Claude API 키

설치

```bash
git clone https://github.com/chiyeon01/arduino-dr.git
cd arduino-dr
flutter pub get
```

API 키 설정: `.env.example`을 `.env`로 복사한 뒤 키를 넣습니다. `.env` 파일이 없으면 빌드가 되지 않습니다.

```bash
cp .env.example .env
```

```
ANTHROPIC_API_KEY=발급받은_키
```

`.env`는 `.gitignore`에 들어 있어서 저장소에 올라가지 않습니다.

실행

```bash
flutter run
flutter test
```

## 폴더 구조

```
lib/
  main.dart            앱 시작, .env 로드
  screens/             화면 (홈, 코드 검사, 배선 촬영, 진단 결과, 센서 검색/촬영/사용법)
  services/            Claude API 호출, 문서 읽기
  prompts/             화면별 프롬프트와 출력 형식
  utils/               API 호출 도우미, 회전 계산
  vision/              TFLite 전선 분할, 끝점 계산
  models/              데이터 모델
  widgets/             카메라, 배선도, 버튼 등 공용 위젯
  constants/           색, 폰트, 센서 목록
  debug/               PC 테스트용 샘플 사진 연결
  arduino_example/     예제 스케치 (led_button.ino)
assets/
  models/              wire_seg.tflite, labels.txt
  sample_wiring/       테스트용 샘플 배선 사진 (case0~5)
ml/                    전선 분할 모델 학습 노트북과 설명
tools/                 샘플 배선 그림 생성 스크립트
test/                  테스트
```

## 샘플 배선 테스트

`assets/sample_wiring/`에 `led_button.ino` 기준으로 일부러 틀리게 꽂은 배선 사진 6세트가 있습니다.
(정상, D12에 꽂음, LED 반대로 꽂음, 버튼 GND 없음, GND 한 칸 밀림, GND 대신 5V)
각 케이스의 정답은 [SAMPLE_ANSWERS.md](SAMPLE_ANSWERS.md)에 정리했습니다.

## 모델 학습

모델 선택 이유, 라벨링 방법, Colab 학습 방법은 [ml/WIRE_MODEL_GUIDE.md](ml/WIRE_MODEL_GUIDE.md)에 있습니다.
학습한 모델 넣는 방법은 [assets/models/README.md](assets/models/README.md)를 참고하세요.
