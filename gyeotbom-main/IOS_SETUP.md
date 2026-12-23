# 곁봄 iPhone 설치 안내 (Mac 없이, Windows + VS Code)

## 준비물
- iPhone(iOS 15.5 이상)과 USB 케이블
- GitHub 계정, 무료 Apple ID
- Sideloadly (https://sideloadly.io) 와 Apple 사이트에서 받은 iTunes

## 1. Firebase에 iOS 앱 등록
1. https://console.firebase.google.com 에서 gyeotbom-e20ac 프로젝트 열기
2. 프로젝트 설정 > 앱 추가 > iOS, 번들 ID `com.highfive.gyeotbom`
3. `GoogleService-Info.plist` 다운로드
4. 이 파일을 Claude에게 보내면 앱 설정 코드를 넣어 드립니다.

## 2. GitHub에 올리기
이 폴더의 내용을 저장소 최상위에 올립니다. `.github` 폴더도 포함해야 합니다.
VS Code 왼쪽의 "소스 제어" 에서 커밋 후 푸시하면 됩니다.

## 3. ipa 만들기
저장소 > Actions > "iOS ipa" > Run workflow.
성공하면 실행 결과 아래 Artifacts 에서 `gyeotbom-ipa` 를 받아 압축을 풉니다.
비공개 저장소는 Mac 사용 시간이 제한되니 GitHub 요금 안내를 확인하세요.

## 4. iPhone에 설치
1. iPhone을 연결하고 Sideloadly에 ipa를 끌어다 놓기
2. Apple ID 입력 후 Start
3. iPhone 설정 > 일반 > VPN 및 기기 관리에서 내 Apple ID 신뢰
4. 요청되면 설정 > 개인정보 보호 및 보안 > 개발자 모드 켜기

## 무료 Apple ID의 제한
- 7일마다 다시 설치(갱신)해야 합니다.
- 푸시(APNs)를 쓸 수 없어 전화번호 인증 때 reCAPTCHA 화면을 거칩니다.
- 다른 사람에게 배포(TestFlight, App Store)하려면 Apple Developer 유료 가입이 필요합니다.
  그때는 Codemagic을 쓰면 Mac 없이 서명과 업로드가 가능합니다.
