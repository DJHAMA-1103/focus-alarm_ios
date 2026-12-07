# Focus Alarm iOS 심사 준비

## 스토어 설명

한 번만 울리는 알람이나 요일별 반복 알람을 예약하세요. 잠금 화면에서 시스템 중지 버튼으로 알람을 끄거나, **사진 미션 열기**를 눌러 등록한 장소와 카메라 화면을 비교할 수 있습니다. 사진 미션에서 일치가 확인되면 앱이 아직 울리는 알람을 중지합니다.

무료 버전은 알람 3개와 공통 장소 사진을 제공하며 알람 목록에 배너 광고가 표시될 수 있습니다. 프리미엄은 일회성 구매로 알람 개수 제한과 광고를 제거하고, 알람마다 기본 사진과 요일별 사진을 설정할 수 있게 합니다.

## App Review Notes

1. In the alarm list, tap Add, choose a time a minute or two ahead, and save. Allow alarm access when prompted.
2. In the alarm editor, register a photo of an object or location in the room. Lock the iPhone and wait for the alarm. The system Stop button stops the alarm directly. To test the other path, tap Open Photo Mission, unlock if prompted, and align the live camera with the reference photo. Camera access is required for this path. No account or external accessory is needed.
3. Open Settings in the app to find Premium and Restore Purchases. Premium is a non-consumable purchase. The free version supports three alarms and a shared reference photo. Premium unlocks additional alarms and per-alarm and weekday photos. The Google AdMob banner is limited to the free alarm list, subject to consent and availability.

## 제출 전 설정

- `site/`의 홈페이지, 지원 페이지, 개인정보처리방침을 공개 HTTPS 사이트에 게시합니다. 홈페이지 주소를 App Store Connect 마케팅 URL과 Codemagic `FOCUS_ALARM_MARKETING_URL`에, 개인정보처리방침 주소를 App Store Connect 개인정보처리방침 URL과 `FOCUS_ALARM_PRIVACY_POLICY_URL`에 설정합니다. 지원 URL, 연락처, 연령 등급, 앱 화면 캡처도 등록합니다.
- `site/app-ads.txt`는 기존 Android 앱과 같은 AdMob 게시자 계정을 쓴다는 전제로 준비했습니다. AdMob 콘솔에서 iOS 앱의 게시자 ID를 확인하고, 다르면 콘솔이 제공한 줄로 교체합니다. 마케팅 URL 도메인 루트에 `/app-ads.txt`로 게시합니다. 출시용 아카이브가 공개 파일의 게시자와 운영용 iOS 앱 ID가 일치하는지 검사합니다. App Store 공개 후 AdMob에서 해당 App Store 항목을 연결하고 앱 소유권 확인 및 심사 상태를 확인합니다.
- AdMob에 iOS 앱과 배너 단위를 만들고 UMP 동의 메시지를 구성합니다. 기본값은 비맞춤 광고입니다. 맞춤 광고를 선택한 경우에만 빌드 변수 `FOCUS_ALARM_AD_TRACKING=YES`를 사용합니다. 앱이 ATT를 직접 요청하므로 이 구성에서는 UMP의 별도 IDFA 설명 메시지를 중복으로 활성화하지 않습니다.
- App Store Connect의 개인정보 라벨은 앱과 SDK를 합쳐 신고합니다. 최종 Xcode 아카이브의 개인정보 보고서를 Google 데이터 공개 안내와 대조해 기기 ID, 광고 데이터, 제품 상호작용, 대략적 위치와 진단 데이터가 실제로 사용되는지 확인합니다. 비맞춤 광고 구성에서도 SDK 데이터 수집이 발생할 수 있습니다. 앱 자체 매니페스트와 광고 SDK 매니페스트는 각 번들에 들어갑니다.
- `ITSAppUsesNonExemptEncryption`은 현재 앱 코드에 별도 암호화 기능이 없고 OS 및 SDK의 통상적인 통신을 사용한다는 전제로 `NO`를 설정했습니다. 제출 전 최종 링크된 SDK와 배포 지역의 수출 규정 답변을 확인합니다.
- App Store Connect에서 비소모성 상품 `focus_alarm_premium`을 생성하고 가격, 현지화, 심사 스크린샷을 등록합니다. 첫 인앱 구매는 앱 1.0 제출에 함께 선택합니다. 동일한 상품 ID의 로컬 StoreKit 가격은 테스트 전용입니다.
- 원격 iPhone에서 잠금 화면과 카메라를 검증하고, StoreKit 구매·복원과 무료 배너를 확인합니다. App Store용 서명 빌드가 나오면 Greenlight로 소스와 IPA를 검사하고 Apple 공식 지침으로 결과를 확인합니다.

[Apple 앱 심사 지침](https://developer.apple.com/app-store/review/guidelines/) · [Apple 첫 인앱 구매 제출](https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/submit-an-in-app-purchase) · [Google 광고 SDK 개인정보 공개](https://developers.google.com/admob/ios/privacy/data-disclosure)
