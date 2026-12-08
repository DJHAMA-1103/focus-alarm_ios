# 출시 체크리스트 (Apple Developer Program 결제 후)

순서대로 진행합니다. 한 칸이라도 통과하지 못하면 심사에 제출하지 않습니다.

## 1. 계정 (직접)
- [ ] Apple Developer Program 가입·승인 완료
- [ ] App Store Connect > 비즈니스: **유료 앱 계약** 동의, 세금·은행 정보 입력. 이게 없으면 인앱 구매를 팔 수 없습니다.

## 2. 등록 (README.md 1~6단계)
- [ ] 번들 ID `com.focusalarm.ios`, 앱 이름 "포커스 알람: 사진 미션"
- [ ] App Store Connect API 키 → Codemagic `focus_alarm_release` 그룹에 연결
- [ ] 인앱 구매 `focus_alarm_premium`: 비소모성, ₩1,900, 3개 언어 이름·설명, 심사용 스크린샷 `screenshots/iap-review.png`
- [ ] 연령 등급: 모든 항목 "없음" + **광고 있음**
- [ ] 개인정보 라벨: `privacy-labels.md` 표대로 입력(광고 SDK 4개 항목은 "사용자와 연결됨: 예"). 출시 아카이브의 Xcode Privacy Report와 다시 대조
- [ ] 가격 및 사용 가능 여부: **Apple Silicon Mac**과 **Apple Vision Pro** 배포 체크를 해제. 프로젝트 설정(`SUPPORTS_MAC/XR_DESIGNED_FOR_IPHONE_IPAD = NO`)만 믿지 말고 화면에서 꺼진 것을 확인

## 3. TestFlight 실제 iPhone 테스트 (반려 1위 방지)
Codemagic `ios-app-store-archive`로 빌드한 출시용 빌드를 TestFlight로 설치해 확인합니다.
- [ ] 첫 실행이 오류 없이 뜸. 한국 지역에서는 광고 동의 창이 뜨지 않는 게 정상
- [ ] 알람 추가 → 알람 권한 허용 → 저장
- [ ] "장소 사진 촬영" → 카메라 권한 허용 → 사진 저장
- [ ] "사진 미션 시험하기" → 같은 물체를 비추면 85% 이상, 1.5초 유지 후 완료
- [ ] 1~2분 뒤 알람 → 잠금 화면에서 울림 → "사진 미션 열기" → 미션 완료로 알람이 꺼짐
- [ ] 시스템 중지 버튼으로도 알람이 꺼짐
- [ ] 카메라·알람 권한을 거부한 뒤 앱이 죽지 않고 "설정 열기"가 보임
- [ ] 무료: 알람 4개째 추가 시 프리미엄 화면이 뜸
- [ ] 무료: 홈 하단에 **Google 테스트 배너**가 뜸(TestFlight 기기를 AdMob 테스트 기기로 등록). 실제 광고는 출시 후 AdMob 검토가 끝나야 나오므로 직접 누르지 말 것(무효 클릭)
- [ ] 무료: 설정 > 정보 > "광고 신고"를 누르면 메일 작성 화면이 열림. 프리미엄에서는 이 줄이 보이지 않음
- [ ] Sandbox 계정으로 "구매하기 - ₩1,900" → 구매 완료 → 배너가 사라지고 알람 제한이 풀림
- [ ] 앱 삭제 후 재설치 → "구매 복원" → 프리미엄 복구

## 4. 제출
- [ ] 설명문·키워드·URL: `metadata/` 3개 언어
- [ ] 스크린샷: 6.9인치 `screenshots/ko/`(1320×2868) 6장 + 6.3인치 `screenshots/ko-6.3/`(1206×2622) 6장
- [ ] 심사 메모: `review-notes.txt`
- [ ] **인앱 구매 `focus_alarm_premium`을 1.0 버전에 첨부.** 안 하면 심사 화면에 "상품을 찾을 수 없습니다"가 떠서 반려됩니다.
- [ ] 수출 규정: 암호화 없음 (Info.plist에 이미 신고됨)

## 5. 출시 후
- [ ] AdMob > 앱 > Focus Alarm(iOS) > 스토어 추가 → App Store 페이지 연결 → Google 검토 대기
