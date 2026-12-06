# Codex 요청 4차: App Store 스크린샷 자동 촬영

App Store에는 iOS 실제 화면 스크린샷이 필요합니다. Windows에는 시뮬레이터가 없으므로 Codemagic에서 찍습니다.

## S1. 스크린샷 데모 모드 (앱 코드)
- 실행 인자 `-FocusAlarmScreenshotScene <name>`이 있을 때만 동작합니다. **DEBUG 빌드에서만** 컴파일되게 `#if DEBUG`로 감쌉니다. Release와 App Store 아카이브에는 들어가면 안 됩니다.
- 이 모드에서는 `alarms.json`을 읽거나 쓰지 않습니다. AlarmKit 예약, 권한 요청, 광고, StoreKit 호출도 하지 않습니다. 메모리 안의 예시 데이터만 씁니다.
- 예시 알람(라벨은 현지화합니다):
  - 06:30 매일 "기상 알람", 켜짐
  - 07:00 월·수·금 "운동 알람", 켜짐
  - 08:00 월~금 "출근 알람", 꺼짐
- 장면:
  - `list`: 알람 목록. 광고 자리는 비웁니다.
  - `editor`: 첫 알람의 편집 화면입니다. 장소 사진은 번들에 넣은 예시 이미지를 씁니다.
  - `mission`: 사진 미션 화면입니다. 카메라 대신 예시 이미지를 보여 주고, 일치 점수 90%로 고정합니다.
  - `premium`: 프리미엄 안내 시트입니다. 가격 문구는 "₩1,900" 고정입니다.
  - `settings`: 설정 화면입니다.
- 언어는 기존 `AppLanguage`로 ko, en, ja를 고릅니다. 실행 인자는 `-FocusAlarmScreenshotLanguage ko`입니다.

## S2. Codemagic 워크플로 `ios-screenshots`
- 시뮬레이터용 Debug 빌드를 만듭니다. 기기는 iPhone 17 Pro Max(6.9", 1320×2868)이고, 그런 이름의 기기가 없으면 사용 가능한 6.9" 기기를 씁니다.
- `xcrun simctl status_bar booted override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4`
- 언어 3개 × 장면 5개마다 `simctl launch`로 실행 인자를 넘겨 앱을 띄웁니다. 2초 기다린 뒤 `simctl io booted screenshot screenshots/<lang>/<n>-<scene>.png`로 찍습니다.
- 산출물은 `screenshots/**/*.png`입니다. 해상도가 1320×2868인지 검사하고, 아니면 실패로 처리합니다.
- 인앱 구매 심사용 스크린샷으로 `premium` 장면(ko)을 `screenshots/iap-review.png`로 따로 복사합니다.

## 바꾸지 말 것
- Release 동작, 무료 알람 3개 제한, 광고와 결제 흐름.
- 기존 4개 워크플로.

## 완료 조건
- Release 빌드에 데모 코드가 없어야 합니다(`#if DEBUG`). 항목마다 file:line을 보고합니다.
- 빌드는 저장소를 원격에 올린 뒤 Codemagic에서 확인합니다.
