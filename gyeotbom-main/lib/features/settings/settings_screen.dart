import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import 'care_link_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final s = appState;
        return Scaffold(
          appBar: AppBar(title: const Text('설정')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const _Title('시간 설정'),
              _IntDropdown(
                label: '문구 켜지는 간격',
                value: s.cycleMs,
                options: const {1500: '1.5초', 2000: '2초', 3000: '3초'},
                onChanged: s.updateCycle,
              ),
              _IntDropdown(
                label: '보내기 전 확인 시간',
                value: s.confirmSec,
                options: const {3: '3초', 4: '4초', 5: '5초'},
                onChanged: s.updateConfirm,
              ),
              _IntDropdown(
                label: '응급 요청 취소 시간',
                value: s.emergencySec,
                options: const {5: '5초', 10: '10초', 20: '20초', 30: '30초'},
                onChanged: s.updateEmergency,
              ),
              const SizedBox(height: 16),
              const _Title('신호 설정'),
              const Text(
                '기본 응급 신호는 입을 0.9초 이상 벌리는 동작이에요. 연속 긴 깜빡임 2회도 선택할 수 있어요. 미소는 0.7초 유지하면 감지하고, 눈썹 올림은 기기별 편차가 커서 신호에서 제외했어요. 세 신호는 서로 달라야 해요.',
                style: TextStyle(color: kMuted, fontSize: 13),
              ),
              _SignalDropdown(
                label: '선택 신호',
                purpose: SignalPurpose.select,
                value: s.selectSignal,
              ),
              _SignalDropdown(
                label: '응급 신호',
                purpose: SignalPurpose.emergency,
                value: s.emergencySignal,
              ),
              _SignalDropdown(
                label: '취소 신호',
                purpose: SignalPurpose.cancel,
                value: s.cancelSignal,
              ),
              const SizedBox(height: 16),
              const _Title('글씨 크기와 시연'),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('큰 글씨 모드'),
                subtitle: const Text('전달 문구와 주요 안내를 더 크게 표시해요.'),
                value: s.largeTextMode,
                onChanged: appState.setLargeTextMode,
              ),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('시연용 신호 버튼'),
                subtitle: const Text('카메라 인식 없이 화면 흐름을 시험할 때 사용해요.'),
                children: [
                  _DemoButton(
                    label: '선택 신호 시험',
                    onPressed: appState.onSelectSignal,
                  ),
                  _DemoButton(
                    label: '응급 신호 시험',
                    onPressed: appState.onEmergencySignal,
                  ),
                  _DemoButton(
                    label: '취소 신호 시험',
                    onPressed: appState.onCancelSignal,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const _Title('개인정보'),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('응급 사진을 보호자에게 전송'),
                subtitle: const Text(
                  '응급 카운트다운 완료 뒤 사진 1장을 업로드하고 10분 유효 링크를 문자로 보냅니다. 24시간이 지나면 링크가 만료되고 사진은 정기 삭제돼요.',
                ),
                value: s.emergencyPhotoEnabled,
                onChanged: appState.setEmergencyPhotoEnabled,
              ),
              const Text(
                '얼굴 영상 분석은 기기 안에서 이뤄져요. 응급 사진 전송은 위 설정이 켜진 경우에만 진행되고, 보호자 연결은 상대방이 초대를 수락한 뒤 완료됩니다.',
                style: TextStyle(color: kMuted),
              ),
              const SizedBox(height: 8),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.family_restroom),
                  title: const Text('보호자 연결'),
                  subtitle: const Text('문자로 초대하고 인증된 계정끼리 연결해요.'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const CareLinkScreen(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DemoButton extends StatelessWidget {
  const _DemoButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: OutlinedButton(
          onPressed: onPressed,
          child: Text(label, style: const TextStyle(fontSize: 18)),
        ),
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: kGreen,
        ),
      ),
    );
  }
}

class _IntDropdown extends StatelessWidget {
  const _IntDropdown({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final int value;
  final Map<int, String> options;
  final void Function(int) onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(label, style: const TextStyle(fontSize: 16))),
        DropdownButton<int>(
          value: value,
          items: [
            for (final e in options.entries)
              DropdownMenuItem(value: e.key, child: Text(e.value)),
          ],
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ],
    );
  }
}

class _SignalDropdown extends StatelessWidget {
  const _SignalDropdown({
    required this.label,
    required this.purpose,
    required this.value,
  });

  final String label;
  final SignalPurpose purpose;
  final SignalType value;

  @override
  Widget build(BuildContext context) {
    final options = switch (purpose) {
      SignalPurpose.select => const [
        SignalType.longBlink,
        SignalType.mouthOpenHold,
        SignalType.smileHold,
      ],
      SignalPurpose.emergency => const [
        SignalType.doubleLongBlink,
        SignalType.mouthOpenHold,
        SignalType.smileHold,
      ],
      SignalPurpose.cancel => const [
        SignalType.headTiltHold,
        SignalType.mouthOpenHold,
        SignalType.smileHold,
      ],
    };
    return Row(
      children: [
        Expanded(child: Text(label, style: const TextStyle(fontSize: 16))),
        DropdownButton<SignalType>(
          value: value,
          items: [
            for (final t in options)
              DropdownMenuItem(value: t, child: Text(t.label)),
          ],
          onChanged: (t) {
            if (t == null) return;
            final ok = appState.setSignal(purpose, t);
            if (!ok) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text('세 신호는 서로 달라야 해요.')));
            }
          },
        ),
      ],
    );
  }
}
