// 테스트용 아두이노 예제: 버튼을 누르면 LED가 켜지고, 시리얼 모니터에 상태를 보여준다.
//
// 준비물: 아두이노 Uno, 빵판, LED 1개, 220Ω 저항 1개, 버튼(택트 스위치) 1개, 점퍼선
//
// 배선
//   LED   : D13 → 220Ω 저항 → LED 긴 다리(+), LED 짧은 다리(-) → GND
//   버튼  : D2 → 버튼 한쪽 다리, 버튼 반대쪽(대각선) 다리 → GND
//           (INPUT_PULLUP을 쓰므로 따로 저항이 필요 없다. 누르면 LOW가 된다.)
//
// 앱에서 시험해 보기
//   1) 오류 판단 → 이 파일(led_button.ino)을 불러와 코드 점검을 해본다.
//   2) 위 배선대로 꽂고 "촬영하고 진단 시작"으로 스캔해본다.
//      일부러 LED를 D12에 꽂거나 GND 선을 빼고 찍으면 진단이 문제를 찾는지 볼 수 있다.

const int LED_PIN = 13;
const int BUTTON_PIN = 2;

bool lastPressed = false;

void setup() {
  Serial.begin(9600);
  pinMode(LED_PIN, OUTPUT);
  pinMode(BUTTON_PIN, INPUT_PULLUP);
  Serial.println("준비 완료: 버튼을 눌러보세요");
}

void loop() {
  // INPUT_PULLUP이라 누르면 LOW
  bool pressed = digitalRead(BUTTON_PIN) == LOW;

  digitalWrite(LED_PIN, pressed ? HIGH : LOW);

  // 상태가 바뀔 때만 출력한다.
  if (pressed != lastPressed) {
    Serial.println(pressed ? "버튼 눌림 → LED 켜짐" : "버튼 뗌 → LED 꺼짐");
    lastPressed = pressed;
  }

  delay(20);  // 버튼 떨림(채터링) 줄이기
}
