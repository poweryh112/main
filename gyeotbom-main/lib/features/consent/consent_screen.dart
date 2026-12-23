import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/theme.dart';

class ConsentScreen extends StatefulWidget {
  const ConsentScreen({super.key});

  @override
  State<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends State<ConsentScreen> {
  bool privacy = false;
  bool camera = false;
  bool notification = false;
  bool emergencyPhoto = false;

  @override
  Widget build(BuildContext context) {
    final allAgreed = privacy && camera && notification;
    return Scaffold(
      appBar: AppBar(title: const Text('권한·동의 안내')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: kMint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  '휴대폰 번호는 계정 인증과 보호자 연결에 사용돼요. 얼굴 영상은 기기에서 분석해요. 응급 사진 전송은 아래에서 선택할 수 있어요.',
                  style: TextStyle(fontSize: 16),
                ),
              ),
              const SizedBox(height: 12),
              CheckboxListTile(
                value: privacy,
                onChanged: (v) => setState(() => privacy = v ?? false),
                title: const Text('[필수] 개인정보 처리 동의'),
                subtitle: const Text('전화번호 인증은 Firebase에서 처리됩니다.'),
              ),
              CheckboxListTile(
                value: emergencyPhoto,
                onChanged: (v) => setState(() => emergencyPhoto = v ?? false),
                title: const Text('[선택] 응급 감지 사진 보호자 전송'),
                subtitle: const Text(
                  '응급 카운트다운 종료 시 사진 1장을 올려 보호자에게 10분 유효 링크로 보냅니다. 24시간이 지나면 링크가 만료되고 사진은 정기 삭제됩니다.',
                ),
              ),
              CheckboxListTile(
                value: camera,
                onChanged: (v) => setState(() => camera = v ?? false),
                title: const Text('[필수] 카메라 사용 동의'),
                subtitle: const Text('영상은 기기 안에서만 분석해요.'),
              ),
              CheckboxListTile(
                value: notification,
                onChanged: (v) => setState(() => notification = v ?? false),
                title: const Text('[필수] 알림 권한'),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF1D5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  '곁봄은 돌봄 보조 앱이에요. 의료 진단이나 응급 자동 판정을 하지 않고, 119 신고를 대신하지 않아요.',
                  style: TextStyle(color: Color(0xFF664A0E)),
                ),
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: FilledButton(
                  onPressed: allAgreed
                      ? () {
                          appState.setEmergencyPhotoEnabled(emergencyPhoto);
                          appState.agree();
                        }
                      : null,
                  child: const Text('시작하기', style: TextStyle(fontSize: 18)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
