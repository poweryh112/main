import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../signal/signal_engine.dart';
import 'camera_box.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> with WidgetsBindingObserver {
  final SignalEngine engine = SignalEngine();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    appState.startCycle();
    appState.setEmergencyCaptureCallback(() async {
      return engine.captureEmergencySnapshot();
    });
    engine.start();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      engine.start();
    } else {
      engine.stop(pause: true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    appState.setEmergencyCaptureCallback(null);
    engine.dispose();
    appState.stopCycle();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final s = appState;
        return Scaffold(
          appBar: AppBar(
            title: const Text(
              '곁봄',
              style: TextStyle(fontWeight: FontWeight.bold, color: kGreen),
            ),
          ),
          body: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CameraBox(
                      engine: engine,
                      faceDetected: s.faceDetected,
                      showPreview: s.showCameraPreview,
                      onTogglePreview: appState.toggleCameraPreview,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      !s.showCameraPreview
                          ? '큰 글씨 문구 (차례로 선택돼요)'
                          : '전달할 문구 (차례로 켜져요)',
                      style: TextStyle(
                        color: kMuted,
                        fontSize: (s.largeTextMode || !s.showCameraPreview)
                            ? 20
                            : 14,
                        fontWeight: (s.largeTextMode || !s.showCameraPreview)
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Expanded(
                      child: ListView.builder(
                        itemCount: s.phrases.length,
                        itemBuilder: (context, i) => _PhraseTile(
                          index: i,
                          text: s.phrases[i],
                          lit: i == s.highlighted,
                          largeText: s.largeTextMode || !s.showCameraPreview,
                        ),
                      ),
                    ),
                    _EmergencyHint(
                      label: s.emergencySignal.label,
                      largeText: s.largeTextMode || !s.showCameraPreview,
                    ),
                    if (s.notice != null) _NoticeBar(message: s.notice!),
                  ],
                ),
              ),
              if (s.phase != Phase.idle) _WaitOverlay(state: s),
            ],
          ),
        );
      },
    );
  }
}

class _PhraseTile extends StatelessWidget {
  const _PhraseTile({
    required this.index,
    required this.text,
    required this.lit,
    required this.largeText,
  });

  final int index;
  final String text;
  final bool lit;
  final bool largeText;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: EdgeInsets.symmetric(
        horizontal: 14,
        vertical: largeText ? 16 : 12,
      ),
      decoration: BoxDecoration(
        color: lit ? kGreen : kMint,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Text(
            '${index + 1}',
            style: TextStyle(color: lit ? Colors.white70 : kMuted),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: largeText ? 25 : 18,
                fontWeight: lit ? FontWeight.bold : FontWeight.normal,
                color: lit ? Colors.white : kInk,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmergencyHint extends StatelessWidget {
  const _EmergencyHint({required this.label, required this.largeText});

  final String label;
  final bool largeText;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: kRedSoft,
        border: Border.all(color: kRed),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        '응급 신호: $label',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: kRed,
          fontWeight: FontWeight.bold,
          fontSize: largeText ? 18 : 14,
        ),
      ),
    );
  }
}

class _NoticeBar extends StatelessWidget {
  const _NoticeBar({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kDark,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(message, style: const TextStyle(color: Colors.white)),
    );
  }
}

class _WaitOverlay extends StatelessWidget {
  const _WaitOverlay({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final emergency = state.pendingType == LogType.emergency;
    final sending = state.phase == Phase.sending;
    final bg = emergency ? const Color(0xF2781C17) : const Color(0xF217513E);
    final String title;
    if (sending) {
      title = '보호자에게 알리는 중이에요';
    } else if (emergency) {
      title = '응급 신호를 감지했어요';
    } else {
      title = '“${state.pendingText}” 전달 준비';
    }
    return Positioned.fill(
      child: Container(
        color: bg,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 24),
            if (sending)
              const CircularProgressIndicator(color: Colors.white)
            else ...[
              Container(
                width: 140,
                height: 140,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 5),
                ),
                child: Text(
                  '${state.remaining}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 64,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              LinearProgressIndicator(
                value: state.totalSec == 0
                    ? 0
                    : state.remaining / state.totalSec,
                color: Colors.white,
                backgroundColor: Colors.white24,
                minHeight: 8,
              ),
              const SizedBox(height: 12),
              Text(
                '잘못 감지됐다면 취소해 주세요. (${state.cancelSignal.label})',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                height: 96,
                child: FilledButton(
                  onPressed: () => state.onCancelSignal(),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: kInk,
                  ),
                  child: const Text(
                    '취소',
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
