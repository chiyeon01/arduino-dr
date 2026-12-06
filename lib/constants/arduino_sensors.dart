import 'package:arduino_checker/models/arduino_sensor.dart';

/// 센서 찾기 목록.
///
/// 아두이노 공식 문서 사이트(docs.arduino.cc)의 sitemap에서 센서·입력 모듈 페이지를 골라 만들었다.
/// (2026-11-12 기준, 모든 주소와 원본 마크다운 파일이 있는 것을 확인함)
/// - Modulino: 아두이노 공식 센서 모듈 시리즈의 사용법 튜토리얼 (/tutorials/modulino-*)
/// - 기본 예제: 아두이노 IDE에 들어 있는 예제의 공식 설명 페이지 (/built-in-examples/...)
/// - 튜토리얼: 공식 튜토리얼 페이지 (/tutorials/..., /learn/...)
/// - 보드 내장 센서: Nano 33 BLE Sense Rev2에 달린 센서 튜토리얼
/// sourcePath는 각 페이지의 page-data.json에 적힌 원본 파일 경로다.
/// 앱 안에서 매번 사이트 목록을 읽어오지 않는 이유: 사이트 구조가 바뀌면 앱이 깨지고,
/// Flutter 웹에서는 브라우저 보안(CORS) 때문에 docs.arduino.cc를 바로 읽을 수 없다.
/// 목록에 없는 센서는 다이얼로그에서 링크를 직접 붙이면 된다.
final List<ArduinoSensor> arduinoSensors = [
  // 거리·움직임
  ArduinoSensor(
    name: 'Ping Ultrasonic Range Finder',
    koreanName: '초음파 거리 센서 (HC-SR04 비슷한 센서)',
    category: '거리·움직임',
    url: 'https://docs.arduino.cc/built-in-examples/sensors/Ping/',
    sourcePath: 'built-in-examples/06.sensors/Ping/Ping.md',
  ),
  ArduinoSensor(
    name: 'Modulino Distance',
    koreanName: '모듈리노 거리 센서 (ToF)',
    category: '거리·움직임',
    url: 'https://docs.arduino.cc/tutorials/modulino-distance/how-distance/',
    sourcePath:
        'hardware/modulino/modulino-nodes/modulino-distance/tutorials/how-distance/content.md',
  ),
  ArduinoSensor(
    name: 'Modulino Movement',
    koreanName: '모듈리노 움직임 센서 (가속도·자이로)',
    category: '거리·움직임',
    url: 'https://docs.arduino.cc/tutorials/modulino-movement/how-movement/',
    sourcePath:
        'hardware/modulino/modulino-nodes/modulino-movement/tutorials/how-movement/content.md',
  ),
  ArduinoSensor(
    name: 'ADXL3xx Accelerometer',
    koreanName: '가속도 센서 (ADXL3xx)',
    category: '거리·움직임',
    url: 'https://docs.arduino.cc/built-in-examples/sensors/ADXL3xx/',
    sourcePath: 'built-in-examples/06.sensors/ADXL3xx/ADXL3xx.md',
  ),
  ArduinoSensor(
    name: 'Memsic 2125 Accelerometer',
    koreanName: '2축 가속도 센서 (Memsic 2125)',
    category: '거리·움직임',
    url: 'https://docs.arduino.cc/built-in-examples/sensors/Memsic2125/',
    sourcePath: 'built-in-examples/06.sensors/Memsic2125/Memsic2125.md',
  ),
  ArduinoSensor(
    name: 'Tilt Sensor',
    koreanName: '기울기 센서',
    category: '거리·움직임',
    url: 'https://docs.arduino.cc/tutorials/generic/tilt-sensor/',
    sourcePath: 'tutorials/generic/tilt-sensor/tilt-sensor.md',
  ),

  // 빛·소리
  ArduinoSensor(
    name: 'Modulino Light',
    koreanName: '모듈리노 빛 센서',
    category: '빛·소리',
    url: 'https://docs.arduino.cc/tutorials/modulino-light/how-light/',
    sourcePath:
        'hardware/modulino/modulino-nodes/modulino-light/tutorials/how-light/how-light.md',
  ),
  ArduinoSensor(
    name: 'Analog Input (Photoresistor)',
    koreanName: '조도 센서 (포토레지스터, CdS)',
    category: '빛·소리',
    url: 'https://docs.arduino.cc/built-in-examples/analog/AnalogInput/',
    sourcePath: 'built-in-examples/03.analog/AnalogInput/AnalogInput.md',
  ),
  ArduinoSensor(
    name: 'Knock Sensor (Piezo)',
    koreanName: '노크 센서 (피에조)',
    category: '빛·소리',
    url: 'https://docs.arduino.cc/built-in-examples/sensors/Knock/',
    sourcePath: 'built-in-examples/06.sensors/Knock/Knock.md',
  ),
  ArduinoSensor(
    name: 'Clap Detector (Microphone)',
    koreanName: '소리 센서 (마이크, 박수 감지)',
    category: '빛·소리',
    url: 'https://docs.arduino.cc/tutorials/generic/clap-detector/',
    sourcePath: 'tutorials/generic/clap-detector/clap-detector.md',
  ),

  // 온도·환경
  ArduinoSensor(
    name: 'Modulino Thermo',
    koreanName: '모듈리노 온습도 센서',
    category: '온도·환경',
    url: 'https://docs.arduino.cc/tutorials/modulino-thermo/how-thermo/',
    sourcePath:
        'hardware/modulino/modulino-nodes/modulino-thermo/tutorials/how-thermo/content.md',
  ),
  ArduinoSensor(
    name: 'DHT Temperature & Humidity Sensor',
    koreanName: 'DHT11 / DHT22 온습도 센서',
    category: '온도·환경',
    url:
        'https://docs.arduino.cc/tutorials/mkr-connector-carrier/connector-dht-to-oled/',
    sourcePath:
        'hardware/mkr/03.carriers/mkr-connector-carrier/tutorials/connector-dht-to-oled/connector-dht-to-oled.md',
  ),
  ArduinoSensor(
    name: 'Barometric Pressure Sensor (SCP1000)',
    koreanName: '기압 센서 (SCP1000)',
    category: '온도·환경',
    url:
        'https://docs.arduino.cc/tutorials/communication/BarometricPressureSensor/',
    sourcePath:
        'tutorials/communication/BarometricPressureSensor/BarometricPressureSensor.md',
  ),

  // 버튼·조작
  ArduinoSensor(
    name: 'Push Button',
    koreanName: '푸시 버튼 (택트 스위치)',
    category: '버튼·조작',
    url: 'https://docs.arduino.cc/built-in-examples/digital/Button/',
    sourcePath: 'built-in-examples/02.digital/Button/Button.md',
  ),
  ArduinoSensor(
    name: 'Potentiometer',
    koreanName: '가변저항 (포텐셔미터)',
    category: '버튼·조작',
    url: 'https://docs.arduino.cc/learn/electronics/potentiometer-basics/',
    sourcePath:
        'learn/04.electronics/08.potentiometer-basics/potentiometer-basics.md',
  ),
  ArduinoSensor(
    name: 'Joystick',
    koreanName: '조이스틱 모듈',
    category: '버튼·조작',
    url: 'https://docs.arduino.cc/tutorials/generic/interfacing-a-joystick/',
    sourcePath:
        'tutorials/generic/interfacing-a-joystick/interfacing-a-joystick.md',
  ),
  ArduinoSensor(
    name: 'Modulino Buttons',
    koreanName: '모듈리노 버튼',
    category: '버튼·조작',
    url: 'https://docs.arduino.cc/tutorials/modulino-buttons/how-buttons/',
    sourcePath:
        'hardware/modulino/modulino-nodes/modulino-buttons/tutorials/how-buttons/content.md',
  ),
  ArduinoSensor(
    name: 'Modulino Knob',
    koreanName: '모듈리노 노브 (로터리 엔코더)',
    category: '버튼·조작',
    url: 'https://docs.arduino.cc/tutorials/modulino-knob/how-knob/',
    sourcePath:
        'hardware/modulino/modulino-nodes/modulino-knob/tutorials/how-knob/content.md',
  ),
  ArduinoSensor(
    name: 'Modulino Joystick',
    koreanName: '모듈리노 조이스틱',
    category: '버튼·조작',
    url: 'https://docs.arduino.cc/tutorials/modulino-joystick/how-joystick/',
    sourcePath:
        'hardware/modulino/modulino-nodes/modulino-joystick/tutorials/how-joystick/how-joystick.md',
  ),

  // 보드 내장 센서 (Nano 33 BLE Sense Rev2)
  ArduinoSensor(
    name: 'Nano 33 BLE Sense Rev2 - Humidity & Temperature',
    koreanName: '나노 33 BLE 센스 내장 온습도 센서',
    category: '보드 내장 센서',
    url:
        'https://docs.arduino.cc/tutorials/nano-33-ble-sense-rev2/humidity-and-temperature-sensor/',
    sourcePath:
        'hardware/nano/boards/nano-33-ble-sense-rev2/tutorials/humidity-and-temperature-sensor/content.md',
  ),
  ArduinoSensor(
    name: 'Nano 33 BLE Sense Rev2 - Accelerometer',
    koreanName: '나노 33 BLE 센스 내장 가속도 센서',
    category: '보드 내장 센서',
    url:
        'https://docs.arduino.cc/tutorials/nano-33-ble-sense-rev2/imu-accelerometer/',
    sourcePath:
        'hardware/nano/boards/nano-33-ble-sense-rev2/tutorials/imu-accelerometer/content.md',
  ),
  ArduinoSensor(
    name: 'Nano 33 BLE Sense Rev2 - Gyroscope',
    koreanName: '나노 33 BLE 센스 내장 자이로 센서',
    category: '보드 내장 센서',
    url:
        'https://docs.arduino.cc/tutorials/nano-33-ble-sense-rev2/imu-gyroscope/',
    sourcePath:
        'hardware/nano/boards/nano-33-ble-sense-rev2/tutorials/imu-gyroscope/content.md',
  ),
  ArduinoSensor(
    name: 'Nano 33 BLE Sense Rev2 - Barometric Pressure',
    koreanName: '나노 33 BLE 센스 내장 기압 센서',
    category: '보드 내장 센서',
    url:
        'https://docs.arduino.cc/tutorials/nano-33-ble-sense-rev2/barometric-sensor/',
    sourcePath:
        'hardware/nano/boards/nano-33-ble-sense/tutorials/barometric-sensor/barometric_sensor.md',
  ),
  ArduinoSensor(
    name: 'Nano 33 BLE Sense Rev2 - Gesture',
    koreanName: '나노 33 BLE 센스 내장 제스처 센서',
    category: '보드 내장 센서',
    url:
        'https://docs.arduino.cc/tutorials/nano-33-ble-sense-rev2/gesture-sensor/',
    sourcePath:
        'hardware/nano/boards/nano-33-ble-sense/tutorials/gesture-sensor/content.md',
  ),
  ArduinoSensor(
    name: 'Nano 33 BLE Sense Rev2 - Proximity',
    koreanName: '나노 33 BLE 센스 내장 근접 센서',
    category: '보드 내장 센서',
    url:
        'https://docs.arduino.cc/tutorials/nano-33-ble-sense-rev2/proximity-sensor/',
    sourcePath:
        'hardware/nano/boards/nano-33-ble-sense/tutorials/proximity-sensor/content.md',
  ),
  ArduinoSensor(
    name: 'Nano 33 BLE Sense Rev2 - RGB Color',
    koreanName: '나노 33 BLE 센스 내장 색 센서',
    category: '보드 내장 센서',
    url:
        'https://docs.arduino.cc/tutorials/nano-33-ble-sense-rev2/rgb-sensor/',
    sourcePath:
        'hardware/nano/boards/nano-33-ble-sense/tutorials/rgb-sensor/content.md',
  ),
  ArduinoSensor(
    name: 'Nano 33 BLE Sense Rev2 - Microphone',
    koreanName: '나노 33 BLE 센스 내장 마이크',
    category: '보드 내장 센서',
    url:
        'https://docs.arduino.cc/tutorials/nano-33-ble-sense-rev2/microphone-sensor/',
    sourcePath:
        'hardware/nano/boards/nano-33-ble-sense-rev2/tutorials/microphone-sensor/microphone_sensor.md',
  ),
];
