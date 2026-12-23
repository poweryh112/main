# 응급 알림 배포 설정

앱과 Cloud Functions 소스는 준비되어 있습니다. 실제 업로드와 문자 발송을 켜려면 Firebase 프로젝트에서 Storage를 시작하고 Blaze 요금제를 연결한 뒤 Twilio 발신 설정을 등록해야 합니다.

1. Firebase Console에서 프로젝트 `gyeotbom-e20ac`의 **Storage > 시작하기**를 진행합니다. 데이터 위치는 가능하면 서울(`asia-northeast3`)으로 선택합니다.
2. Twilio에서 발신 가능한 번호를 준비하고 한국 수신 번호로 발송할 수 있도록 계정·발신자 규정을 완료합니다.
3. 프로젝트 폴더에서 아래 명령을 실행합니다. 각 명령은 입력을 숨겨서 받습니다.

   ```powershell
   firebase functions:secrets:set TWILIO_ACCOUNT_SID --project gyeotbom-e20ac
   firebase functions:secrets:set TWILIO_AUTH_TOKEN --project gyeotbom-e20ac
   firebase functions:secrets:set TWILIO_FROM_NUMBER --project gyeotbom-e20ac
   ```

   `TWILIO_FROM_NUMBER`는 `+`와 국가번호를 포함한 E.164 형식으로 입력합니다.

4. 앱 프로젝트 루트에서 규칙과 함수를 배포합니다.

   ```powershell
   firebase deploy --only firestore:rules,storage,functions --project gyeotbom-e20ac
   ```

5. 앱을 새로 빌드해 설치합니다. 설정에서 **응급 사진을 보호자에게 전송**을 켜면 카운트다운 만료 후 촬영·업로드를 시도합니다. 사진 촬영이나 업로드가 실패하면 문자에는 사진 실패 안내를 넣고 문자 발송은 계속 시도합니다.

링크는 SMS에 포함되는 임의 비밀 토큰으로 확인되며 10분 뒤 만료됩니다. 보호자 연결이 해제되면 즉시 접근을 거부합니다. 이는 SMS 수신자가 링크를 가진 것으로 확인하는 방식이며, 링크를 연 브라우저에서 별도의 Firebase 전화번호 OTP를 다시 요구하지는 않습니다. 사진은 24시간 뒤 접근이 차단되고 정기 작업에서 삭제됩니다.

Twilio 응답의 접수 성공은 통신사 전달 완료를 뜻하지 않습니다. 한국 발신번호 규정, 계정 상태, 수신 단말과 통신사에 따라 실제 수신 여부가 달라질 수 있습니다. Functions 배포 뒤 실제 보호자 번호로 승인된 테스트를 해야 합니다.
