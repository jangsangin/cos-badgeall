# FineasyFix (LSPosed 모듈)

Fineasy(`com.fintech.life`)가 `NfcAdapter.hasFeature(String)`을 찾지 못해
"Service not supported"를 띄우는 문제를 우회합니다.

## 동작
- Fineasy 프로세스에서만 `Class.getMethod` / `getDeclaredMethod`를 후킹합니다.
- 앱이 `android.nfc.NfcAdapter`의 `hasFeature`를 찾다가 실패하면, 항상 `true`를 돌려주는 스텁을 대신 반환합니다.
- 앱이 어떤 feature 문자열을 물었는지 LSPosed 로그에 `FineasyFix:`로 남깁니다.

## 빌드 (GitHub Actions, 폰만으로 가능)
1. GitHub에서 새 저장소를 만들고, 이 폴더의 파일을 모두 올립니다. (`.github` 폴더 포함)
2. 저장소의 Actions 탭에서 `Build APK` 실행이 끝나길 기다립니다.
3. 완료된 실행의 Artifacts에서 `FineasyFix-debug-apk`를 받아 압축을 풀고 APK를 설치합니다.

## 사용
1. LSPosed 관리자 → 모듈 → `Fineasy NFC Fix` 켜기, 범위는 `com.fintech.life`만 선택
2. Fineasy 강제 종료 후 다시 실행
3. 안 되면 LSPosed 로그에서 `FineasyFix:`를 검색해 결과를 알려주세요.
