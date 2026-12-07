# Focus Alarm for iPhone

## Windows 브라우저에서 먼저 보기

`web-preview/index.html`을 브라우저에서 열면 Android 화면을 참고한 알람 목록, 예약, 사진 등록, 잠금 화면과 사진 미션을 체험할 수 있습니다. `예시로 체험하기`는 저장한 설정을 바꾸지 않고 알람을 울립니다. `사진 미션 열기`에서 다른 장소와 같은 장소 예시를 선택해 점수와 1.5초 유지 판정을 비교할 수 있습니다.

브라우저에서 웹캠 권한이 제한되는 경우 이 저장소 루트의 PowerShell에서 아래 명령을 실행하고 `http://127.0.0.1:8765`를 여세요. 파일 선택과 예시 사진은 웹캠 없이도 사용할 수 있습니다.

```powershell
python -m http.server 8765 --bind 127.0.0.1 --directory web-preview
```

웹 미리보기의 알람은 탭이 열려 있을 때 브라우저에서 울립니다. 브라우저가 자동 재생을 막으면 알람 설정의 `미리듣기`를 눌러 소리를 활성화할 수 있습니다. 예약과 기준 사진은 브라우저에 저장됩니다. 웹 일치도는 이미지 구조와 색을 비교하는 미리보기용 계산이며 알람음도 브라우저에서 합성합니다. iPhone의 AlarmKit과 Vision은 iOS 빌드에서 별도로 검증합니다.

## iOS 프로젝트

iOS 26.0 이상에서 동작하도록 설계한 SwiftUI 앱입니다. 알람 추가·수정·삭제, 활성화, 한 번만 울리는 예약, 요일 반복, 알람음 선택과 미리듣기, 한국어·영어·일본어 설정을 제공합니다. Android의 모양과 흐름을 따르면서 iOS의 시간 선택기와 잠금 화면 알람을 사용합니다. 기본 알람음은 시스템이 제공하며 다른 소리와 음량 단계에는 앱에 포함된 음원을 사용합니다. 실제 출력은 iPhone의 시스템 음량 설정도 따릅니다.

무료 버전은 알람 3개와 공통 장소 사진을 제공합니다. 프리미엄은 StoreKit 비소모성 상품 `focus_alarm_premium`을 한 번 구매하면 알람 개수 제한과 광고를 제거하고 알람별 기본 사진 및 요일별 사진을 사용할 수 있게 합니다. 요일 사진이 빠진 경우 기본 사진과 공통 사진 순서로 찾습니다. 구매 복원은 설정에서 실행합니다.

잠금 화면에서 `사진 미션 열기`를 누르면 필요한 경우 iOS가 잠금 해제를 요청합니다. 등록 사진을 카메라 위에 겹쳐 보여주고, Vision에서 일치 상태가 1.5초간 유지되면 미션을 완료합니다. 해당 알람이 여전히 울리는 경우 AlarmKit으로 중지합니다. 시스템 중지 버튼도 항상 사용할 수 있습니다. 기준 사진은 앱 전용 저장소에 보관하고 앱 밖으로 전송하지 않습니다. Vision의 초기 거리 기준은 0.35이며 Android의 OpenCV 점수와 직접 비교할 수 없습니다. 실기기의 같은 장소·다른 장소 샘플로 조정해야 합니다.

## Windows에서 Codemagic 연결

1. 이 iOS 폴더의 프로젝트를 Git에 커밋하고 본인 Git 호스팅의 저장소에 푸시합니다. `codemagic.yaml`은 저장소 루트에 둡니다.
2. Codemagic에서 **Add application**을 선택하고 Git 제공자와 해당 iOS 저장소에 대한 읽기 권한을 연결합니다. 브랜치와 YAML 설정을 선택합니다.
3. **Start new build**에서 `ios-simulator`와 `ios-device-build`를 각각 선택해 실행합니다. 두 워크플로는 Apple Developer 계정 연결 없이 실행할 수 있습니다.
4. `ios-simulator`는 날짜 계산, 요일 사진 선택, 저장 형식, 일치 유지 시간 검증을 먼저 실행합니다. `FocusAlarm-simulator.app.zip`, 홈과 사진 미션 화면 캡처, 빌드 로그를 확인합니다. 사진 미션 캡처는 Debug 실행 인자로 기준 사진이 없는 화면을 엽니다. `ios-device-build`의 `FocusAlarm-iphone-unsigned.app.zip`은 실제 기기 SDK로 컴파일됐는지 확인하는 용도입니다. iPhone 설치용 파일은 아래 서명 워크플로에서 받습니다.
5. Windows에서 시뮬레이터를 조작하려면 빌드 시작 시 **Enable SSH/VNC access**를 체크합니다. 빌드 화면의 **Explore build machine**에 표시된 주소와 임시 자격 증명으로 VNC에 접속합니다. Mac 터미널에서 `open -a Simulator`를 실행하고 설치된 Focus Alarm을 열어 예약 및 취소를 확인합니다. 사진 미션 화면만 확인하려면 앱을 종료한 뒤 `xcrun simctl launch booted com.focusalarm.ios -photo-mission-preview`를 실행합니다.

[Codemagic 앱 연결](https://docs.codemagic.io/getting-started/adding-apps/) · [Windows에서 Codemagic 원격 접속](https://docs.codemagic.io/troubleshooting/accessing-builder-machine-via-ssh/)

## 프리미엄과 광고 테스트

- Codemagic에서 저비용 검증을 시작할 때 개인 계정의 Mac mini M2 무료 잔여 시간을 확인합니다. VNC로 Xcode를 열어 `FocusAlarm` 스킴으로 시뮬레이터에서 **Run**을 선택하면 스킴에 연결된 `FocusAlarm.storekit`의 로컬 테스트 상품을 사용할 수 있습니다. 이 테스트 가격으로 실제 결제가 발생하지 않습니다. 결제 성공과 취소, 알람 4개 이상, 요일별 사진, 구매 복원을 확인합니다. 단순 `simctl launch`로는 로컬 구매 환경을 확인하지 않습니다.
- Debug에서는 Google 테스트 배너를 사용합니다. 무료 사용자의 알람 목록 하단에 표시하며, 광고 준비나 동의가 끝나지 않으면 배너 영역은 비워 둡니다. 프리미엄 또는 알람·카메라 화면에는 광고를 표시하지 않습니다. Chrome 미리보기의 테스트 배너는 화면 배치 확인용입니다.
- App Store용 빌드는 Apple Distribution 인증서와 App Store 프로비저닝 프로필을 연결한 후 `ios-app-store-archive`에서 생성합니다. Codemagic 변수 그룹 `focus_alarm_release`에 iOS용 `ADMOB_APP_ID`, `ADMOB_BANNER_ID`, 공개 HTTPS `FOCUS_ALARM_PRIVACY_POLICY_URL`을 설정합니다. 기본값은 비맞춤 광고입니다. 아카이브 워크플로는 서명된 IPA를 내보냅니다. App Store Connect에는 이 워크플로의 IPA만 올립니다. 다른 워크플로는 테스트 광고 ID를 사용합니다. AdMob의 배너 광고 단위는 자동 새로고침(예: 60초)을 켜 둡니다. 앱은 첫 광고를 받지 못한 경우에만 다시 요청합니다.
- `focus_alarm_release`의 `FOCUS_ALARM_MARKETING_URL`에는 App Store와 같은 개발자 사이트 주소를 설정합니다. 사이트 루트의 `app-ads.txt`에 운영용 AdMob 게시자 항목이 있는지 아카이브 전에 검사합니다. 앱 설명과 심사 메모, 개인정보 공개와 첫 인앱 구매 제출 절차는 [App Store 심사 준비](APP_STORE.md)를 참고하세요.

[Apple 로컬 StoreKit 테스트](https://developer.apple.com/documentation/xcode/setting-up-storekit-testing-in-xcode) · [Google iOS 광고 설정](https://developers.google.com/admob/ios/quick-start) · [Google UMP](https://developers.google.com/admob/ios/privacy)

## 설치 가능한 iPhone 빌드

1. Apple Developer Program 팀의 **Certificates, Identifiers & Profiles**에서 명시적 App ID `com.focusalarm.ios`를 등록합니다. 해당 ID를 사용할 수 없으면 `FocusAlarm.xcodeproj/project.pbxproj`의 Debug/Release 번들 ID와 `codemagic.yaml`의 `ios_signing.bundle_identifier`를 팀의 ID로 함께 바꿉니다.
2. 테스트 iPhone의 UDID를 Apple Developer의 **Devices**에 등록합니다. 원격 기기라면 서비스 제공자에게 UDID 등록 또는 자체 재서명 조건을 먼저 확인합니다.
3. Codemagic 팀의 **Code signing identities**에 Apple Distribution 인증서와 개인 키가 든 `.p12`를 추가합니다. 기존 인증서 파일이 없다면 Codemagic의 **Team integrations → Developer Portal → Manage keys**에서 App Store Connect API 키를 연결하고 **iOS certificates → Generate certificate**로 생성할 수 있습니다.
4. Apple Developer의 **Profiles**에서 같은 App ID, Apple Distribution 인증서, 테스트 UDID를 선택해 Ad Hoc 프로파일을 생성합니다. Codemagic의 **iOS provisioning profiles**에서 업로드하거나 연결한 API 키로 가져옵니다. 인증서 및 API 키 파일은 Codemagic 설정에 보관합니다.
5. `ios-device-ad-hoc`을 실행하고 **Artifacts**에서 서명된 `.ipa`를 내려받습니다. 이 워크플로는 파일 내보내기까지 수행합니다.

[Codemagic iOS 서명 설정](https://docs.codemagic.io/yaml-code-signing/signing-ios/)

## 원격 실기기에서 확인할 항목

AWS Device Farm Remote Access를 사용하는 경우 콘솔의 기기 목록에서 iOS 26 이상 iPhone을 선택한 뒤 세션의 **Install app**에서 `.ipa`를 올립니다. 재서명이 적용될 수 있으므로 설치 방식과 잠금 제어, 소리 확인, 후면 카메라 접근을 세션에서 지원하는지 먼저 확인합니다. 브라우저 화면에서 잠금 버튼이 제공되지 않으면 세션의 Appium 연결이 `mobile: lock`과 `mobile: isLocked`를 지원하는지 확인합니다. 소리를 들을 수 없는 세션에서는 잠금 화면 표시만 확인한 것으로 기록합니다.

1. 알람을 3개 추가한 뒤 무료 버전의 네 번째 추가가 프리미엄 화면으로 이어지는지 확인합니다. 앱을 다시 열어도 시간이 표시되는지, 알람을 수정·비활성화·삭제한 뒤 이전 시간이 울리지 않는지 확인합니다.
2. 일회성 알람과 요일 반복 알람을 각각 예약합니다. 잠금 화면 표시와 소리, 시스템 중지 후 일회성 알람만 꺼지고 반복 알람은 다음 예약 상태를 유지하는지 확인합니다. 서로 다른 알람음과 음량도 비교합니다.
3. 장소 사진을 촬영·저장하고 잠금 화면의 `사진 미션 열기`를 누릅니다. 앱을 백그라운드에 둔 경우와 완전히 종료한 경우를 각각 확인합니다. 다른 장소 및 일치가 중간에 끊긴 경우는 통과하지 않고 같은 장소인 경우 1.5초 후 완료되는지 확인합니다.
4. 카메라 권한을 거부하거나 사진을 삭제한 상태에서도 시스템 버튼으로 알람을 중지할 수 있는지 확인합니다. 프리미엄에서는 요일별 사진과 기본 사진 전환, 복원 후 광고 제거를 확인합니다.
5. iOS 26.0과 26.1 이상에서 각 버전의 시스템 중지와 사진 미션 진입을 확인합니다. 원격 기기에서 소리·잠금·카메라를 사용할 수 없다면 해당 항목을 미확인으로 기록합니다.

[AWS Device Farm 원격 세션](https://docs.aws.amazon.com/devicefarm/latest/developerguide/how-to-use-session.html) · [Appium iOS 잠금 제어](https://appium.github.io/appium-xcuitest-driver/latest/reference/execute-methods/#mobile-lock)
