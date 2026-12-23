import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'send_repository.dart';
import 'emergency_alert_repository.dart';

/// idle: 감시 중 / selectWait: 선택 대기(3초) / countdown: 응급 취소 유예(10초) / sending: 전송 중
enum Phase { idle, selectWait, countdown, sending }

class AppState extends ChangeNotifier {
  AppState();

  final List<String> phrases = const [
    '도움이 필요해요',
    '불편해요',
    '괜찮아요',
    '물 주세요',
    '화장실 가고 싶어요',
    '아파요',
  ];

  // ---------- 설정 ----------
  int cycleMs = 2000; // 문구 순환 간격(밀리초)
  int confirmSec = 3; // 선택 후 전송 전 확인 시간
  int emergencySec = 10; // 응급 취소 유예 시간
  SignalType selectSignal = SignalType.longBlink;
  SignalType emergencySignal = SignalType.mouthOpenHold;
  SignalType cancelSignal = SignalType.headTiltHold;

  // ---------- 상태 ----------
  bool consented = false;
  bool introCompleted = false;
  bool faceDetected = false;
  bool showCameraPreview = true;
  bool largeTextMode = false;
  bool emergencyPhotoEnabled = false;
  Future<String?> Function()? _captureEmergencyPhoto;
  EmergencyAlertRepository? _emergencyRepository;
  bool firebaseReady = false;
  String? firebaseError;
  SharedPreferences? _preferences;
  Phase phase = Phase.idle;
  int highlighted = 0;
  int remaining = 0;
  int totalSec = 0;
  LogType? pendingType;
  String? pendingText;
  String? notice;
  final List<SendLog> logs = [];
  SendRepository? _sendRepository;
  SendRepository get _repository => _sendRepository ??= SendRepository();

  Timer? _cycleTimer;
  Timer? _waitTimer;
  Timer? _noticeTimer;

  void agree() {
    consented = true;
    unawaited(_preferences?.setBool('consented', true));
    notifyListeners();
  }

  void loadLocalPreferences(SharedPreferences preferences) {
    _preferences = preferences;
    // Intro is a short launch animation and should run every time the app opens.
    introCompleted = false;
    consented = preferences.getBool('consented') ?? false;
    largeTextMode = preferences.getBool('large_text_mode') ?? false;
    emergencyPhotoEnabled =
        preferences.getBool('emergency_photo_enabled') ?? false;
  }

  void completeIntro() {
    introCompleted = true;
    notifyListeners();
  }

  // ---------- 문구 순환 ----------
  void startCycle() {
    _cycleTimer?.cancel();
    _cycleTimer = Timer.periodic(Duration(milliseconds: cycleMs), (_) {
      if (phase == Phase.idle && faceDetected) {
        highlighted = (highlighted + 1) % phrases.length;
        notifyListeners();
      }
    });
  }

  void stopCycle() {
    _cycleTimer?.cancel();
    _cycleTimer = null;
  }

  void setFace(bool value) {
    faceDetected = value;
    notifyListeners();
  }

  void toggleCameraPreview() {
    showCameraPreview = !showCameraPreview;
    notifyListeners();
  }

  void setLargeTextMode(bool enabled) {
    largeTextMode = enabled;
    unawaited(_preferences?.setBool('large_text_mode', enabled));
    notifyListeners();
  }

  void setEmergencyPhotoEnabled(bool enabled) {
    emergencyPhotoEnabled = enabled;
    unawaited(_preferences?.setBool('emergency_photo_enabled', enabled));
    notifyListeners();
  }

  void setEmergencyCaptureCallback(Future<String?> Function()? callback) {
    _captureEmergencyPhoto = callback;
  }

  void setFirebaseStatus({required bool ready, String? error}) {
    firebaseReady = ready;
    firebaseError = error;
    notifyListeners();
  }

  // ---------- 신호 (시연 버튼과 카메라 인식이 모두 여기를 호출) ----------
  void onSelectSignal({int? index}) {
    if (phase != Phase.idle) return;
    final i = index ?? highlighted;
    _startWait(LogType.message, phrases[i], confirmSec);
  }

  void onEmergencySignal() {
    if (phase != Phase.idle) return;
    _startWait(LogType.emergency, null, emergencySec);
  }

  void onCancelSignal() {
    if (phase == Phase.selectWait || phase == Phase.countdown) {
      _cancel();
    }
  }

  void _startWait(LogType type, String? text, int seconds) {
    pendingType = type;
    pendingText = text;
    totalSec = seconds;
    remaining = seconds;
    phase = type == LogType.emergency ? Phase.countdown : Phase.selectWait;
    notifyListeners();

    _waitTimer?.cancel();
    _waitTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      remaining--;
      if (remaining <= 0) {
        timer.cancel();
        _send();
      } else {
        notifyListeners();
      }
    });
  }

  void _cancel() {
    _waitTimer?.cancel();
    final type = pendingType;
    if (type != null) {
      final occurredAt = DateTime.now();
      _addLog(type, pendingText, LogStatus.canceled, time: occurredAt);
      if (firebaseReady) {
        unawaited(_saveCanceled(type, pendingText, occurredAt));
      }
    }
    _showNotice('취소했어요. 보호자에게 보내지 않았어요.');
    _reset();
  }

  Future<void> _send() async {
    final type = pendingType;
    if (type == null) return;
    final text = pendingText;
    phase = Phase.sending;
    remaining = 0;
    notifyListeners();

    final occurredAt = DateTime.now();
    final saved =
        firebaseReady &&
        await _repository.save(
          type: type,
          text: text,
          status: LogStatus.requested,
          occurredAt: occurredAt,
        );
    if (type == LogType.emergency && firebaseReady) {
      String? imagePath;
      if (emergencyPhotoEnabled) {
        imagePath = await _captureEmergencyPhoto?.call();
      }
      try {
        final result =
            await (_emergencyRepository ??= EmergencyAlertRepository()).send(
              occurredAt: occurredAt,
              signal: emergencySignal.label,
              imagePath: imagePath,
              mediaRequested: emergencyPhotoEnabled,
            );
        _addLog(type, text, LogStatus.requested, time: occurredAt);
        _showNotice(
          '보호자 ${result.submittedCount}명에게 문자 전송을 요청했어요. '
          '${result.mediaAttached ? '응급 사진 링크를 포함했어요.' : '문자에 감지 시각과 신호 정보를 담았어요.'}',
        );
      } catch (error) {
        _addLog(type, text, LogStatus.failed, time: occurredAt);
        _showNotice('응급 문자 전송에 실패했어요. 보호자 연결과 Firebase 문자 설정을 확인해 주세요.');
        debugPrint('응급 알림 요청 실패: $error');
      }
    } else {
      _addLog(
        type,
        text,
        saved ? LogStatus.requested : LogStatus.failed,
        time: occurredAt,
      );
      _showNotice(
        saved
            ? '전달 요청을 Firebase 이력에 저장했어요.'
            : 'Firebase 저장에 실패했어요. 연결과 로그인 상태를 확인해 주세요.',
      );
    }
    _reset();
  }

  Future<void> _saveCanceled(
    LogType type,
    String? text,
    DateTime occurredAt,
  ) async {
    final saved = await _repository.save(
      type: type,
      text: text,
      status: LogStatus.canceled,
      occurredAt: occurredAt,
    );
    if (!saved) {
      _showNotice('취소는 됐지만 Firebase 이력 저장에 실패했어요.');
    }
  }

  void _reset() {
    phase = Phase.idle;
    pendingType = null;
    pendingText = null;
    notifyListeners();
  }

  void _addLog(LogType type, String? text, LogStatus status, {DateTime? time}) {
    logs.insert(
      0,
      SendLog(
        time: time ?? DateTime.now(),
        type: type,
        status: status,
        text: text,
      ),
    );
  }

  void _showNotice(String message) {
    notice = message;
    notifyListeners();
    _noticeTimer?.cancel();
    _noticeTimer = Timer(const Duration(seconds: 3), () {
      notice = null;
      notifyListeners();
    });
  }

  // ---------- 설정 변경 ----------
  void updateCycle(int ms) {
    cycleMs = ms;
    if (_cycleTimer != null) startCycle();
    notifyListeners();
  }

  void updateConfirm(int sec) {
    confirmSec = sec;
    notifyListeners();
  }

  void updateEmergency(int sec) {
    emergencySec = sec;
    notifyListeners();
  }

  /// 세 신호가 서로 같으면 false를 돌려주고 바꾸지 않습니다.
  bool setSignal(SignalPurpose purpose, SignalType type) {
    final others = <SignalType>[
      if (purpose != SignalPurpose.select) selectSignal,
      if (purpose != SignalPurpose.emergency) emergencySignal,
      if (purpose != SignalPurpose.cancel) cancelSignal,
    ];
    if (others.contains(type)) return false;
    switch (purpose) {
      case SignalPurpose.select:
        selectSignal = type;
      case SignalPurpose.emergency:
        emergencySignal = type;
      case SignalPurpose.cancel:
        cancelSignal = type;
    }
    notifyListeners();
    return true;
  }
}

/// 앱 어디서나 쓰는 하나뿐인 상태 객체
final AppState appState = AppState();
