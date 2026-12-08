# App Store 등록 실행서 (asc CLI)

도구: [rorkai/App-Store-Connect-CLI](https://github.com/rorkai/App-Store-Connect-CLI) (`asc`, MIT, Windows exe 있음)
스킬: [rorkai/app-store-connect-cli-skills](https://github.com/rorkai/app-store-connect-cli-skills) (`asc install-skills`)

이 폴더의 파일은 아래 명령에 그대로 넣는 입력값입니다. `APP_ID`는 1단계에서 나온 숫자 ID입니다.

## 0. 준비 (사람이 한 번만)

```bash
asc telemetry disable
asc web auth login --apple-id "<Apple ID>"          # 2단계 인증 입력
asc web api-keys create --name "Focus Alarm CLI" --output-dir ~/.asc/keys
asc auth login --name FocusAlarm --key-id <KEY_ID> --issuer-id <ISSUER_ID> --private-key ~/.asc/keys/AuthKey_<KEY_ID>.p8
```

## 1. 앱 생성

```bash
asc bundle-ids create --identifier "com.focusalarm.ios" --name "Focus Alarm" --platform IOS
asc web apps create --name "포커스 알람: 사진 미션" --bundle-id "com.focusalarm.ios" --sku "FOCUSALARMIOS1" --if-exists skip
asc apps list --bundle-id "com.focusalarm.ios"      # APP_ID 확인
asc categories set --app APP_ID --primary UTILITIES --secondary LIFESTYLE
asc pricing availability create --app APP_ID --all-territories --available true --available-in-new-territories true --if-exists skip
```

## 2. 설명·키워드·URL (ko / en-US / ja)

`site/`는 GitHub Pages(gh-pages 브랜치)로 게시됩니다: 개인정보처리방침 https://djhama-1103.github.io/focus-alarm_ios/privacy.html, 지원 https://djhama-1103.github.io/focus-alarm_ios/support.html, 마케팅 https://djhama-1103.github.io/focus-alarm_ios/. 다시 게시하려면 `git subtree split --prefix site -b gh-pages && git push origin gh-pages`. AdMob용 `app-ads.txt`는 도메인 루트(https://djhama-1103.github.io/app-ads.txt, 저장소 DJHAMA-1103.github.io)에 따로 있습니다. `site/app-ads.txt`를 바꾸면 그쪽도 같이 바꿉니다. 마케팅 URL은 개발자 홈페이지 주소입니다. Google은 그 주소의 도메인 루트에서 `/app-ads.txt`를 찾습니다.

```bash
asc metadata validate --dir appstore/metadata --check-urls
asc metadata push --app APP_ID --version 1.0 --dir appstore/metadata --dry-run
asc metadata push --app APP_ID --version 1.0 --dir appstore/metadata --if-exists update
```

## 3. 연령 등급 (2026 설문)

해당 항목 없음 + 광고 있음:

```bash
asc age-rating edit --app APP_ID --all-none --advertising true
asc age-rating view --app APP_ID --output json --pretty
```

## 4. 인앱 구매 `focus_alarm_premium`

앱 코드(`PremiumStore.productID`)와 같은 ID여야 합니다. 가격은 안드로이드와 같은 ₩1,900을 기준으로 합니다(한국 기준, 다른 나라는 Apple 자동 환산).

```bash
asc iap create --app APP_ID --type NON_CONSUMABLE --ref-name "Premium" --product-id "focus_alarm_premium" \
  --review-note "Settings > Premium. Unlocks unlimited alarms, removes ads, enables per-alarm and weekday photos."
asc iap versions list --iap-id IAP_ID               # 없을 때만 versions create
asc iap versions localizations create --version-id IAP_VERSION_ID --locale ko --name "프리미엄" --description "알람 무제한, 광고 제거, 요일별 사진"
asc iap versions localizations create --version-id IAP_VERSION_ID --locale en-US --name "Premium" --description "Unlimited alarms, no ads, weekday photos"
asc iap versions localizations create --version-id IAP_VERSION_ID --locale ja --name "プレミアム" --description "アラーム無制限、広告なし、曜日別写真"
asc iap pricing price-points list --iap-id IAP_ID   # KOR 1900 가격점 ID 찾기
asc iap pricing schedules create --iap-id IAP_ID --base-territory "KOR" --prices "PRICE_POINT_ID:<오늘 날짜>"
asc iap pricing availability set --iap-id IAP_ID --territories "<전체 또는 목록>"
asc iap review-screenshots create --iap-id IAP_ID --file appstore/screenshots/iap-review.png
```

첫 인앱 구매는 앱 1.0 심사 제출 때 함께 선택합니다.

## 5. 개인정보 라벨 (App Privacy)

```bash
asc web privacy catalog                              # 사용할 수 있는 토큰 확인
asc web privacy pull --app APP_ID --output json > appstore/privacy.json
# privacy-labels.md 내용대로 privacy.json 수정
asc web privacy plan --app APP_ID --file appstore/privacy.json
asc web privacy apply --app APP_ID --file appstore/privacy.json --confirm
asc web privacy publish --app APP_ID --confirm
```

## 6. 심사 정보

연락처와 심사 메모는 `review-notes.txt`를 사용합니다(`asc review details-update --notes`).

## 7. 스크린샷

iOS 실제 화면이어야 합니다(안드로이드 홍보 이미지는 사용 불가). 6.9" (1320×2868) 세트를 Codemagic 시뮬레이터에서 찍은 뒤:

```bash
asc screenshots upload --version-localization LOC_ID --path appstore/screenshots/ko --device-type IPHONE_69 --replace --confirm
asc screenshots upload --version-localization LOC_ID --path appstore/screenshots/ko-6.3 --device-type IPHONE_63 --replace --confirm
```

## 8. 마지막 검사

```bash
asc validate --app APP_ID --version 1.0 --deep --strict
asc review doctor --app APP_ID
```
