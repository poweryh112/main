enum LogType { message, emergency }

enum LogStatus { requested, sent, failed, canceled }

enum SignalPurpose { select, emergency, cancel }

enum SignalType {
  longBlink,
  doubleLongBlink,
  headTiltHold,
  mouthOpenHold,
  smileHold,
}

extension SignalTypeLabel on SignalType {
  String get label {
    switch (this) {
      case SignalType.longBlink:
        return '긴 깜빡임';
      case SignalType.doubleLongBlink:
        return '연속 긴 깜빡임 2회';
      case SignalType.headTiltHold:
        return '고개 기울임 유지';
      case SignalType.mouthOpenHold:
        return '입 벌림 유지';
      case SignalType.smileHold:
        return '미소 유지';
    }
  }
}

class SendLog {
  const SendLog({
    required this.time,
    required this.type,
    required this.status,
    this.text,
  });

  final DateTime time;
  final LogType type;
  final LogStatus status;
  final String? text;

  String get title {
    final canceled = status == LogStatus.canceled;
    if (type == LogType.emergency) {
      return canceled ? '응급 요청 취소' : '응급 요청';
    }
    return canceled ? '메시지 취소 “$text”' : '메시지 “$text”';
  }

  String get statusText {
    switch (status) {
      case LogStatus.requested:
        return '접수됨';
      case LogStatus.sent:
        return '전송 완료';
      case LogStatus.failed:
        return '전송 실패';
      case LogStatus.canceled:
        return '취소됨';
    }
  }

  String get timeText {
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}
