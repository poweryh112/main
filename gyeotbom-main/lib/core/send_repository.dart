import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'models.dart';

/// Reads and writes the signed-in user's delivery history in Firestore.
class SendRepository {
  SendRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  Stream<List<SendLog>> watchHistory() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      return Stream.error(StateError('Firebase 로그인이 되어 있지 않습니다.'));
    }

    return _firestore
        .collection('send_logs')
        .where('user_id', isEqualTo: uid)
        .snapshots()
        .map((snapshot) {
          final logs = snapshot.docs.map(_toSendLog).toList();
          logs.sort((a, b) => b.time.compareTo(a.time));
          return logs;
        });
  }

  Future<bool> save({
    required LogType type,
    required String? text,
    required LogStatus status,
    required DateTime occurredAt,
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return false;

    final clientKey = '${uid}_${occurredAt.microsecondsSinceEpoch}';
    final firestoreStatus = switch (status) {
      LogStatus.sent || LogStatus.requested => 'REQUESTED',
      LogStatus.canceled => 'CANCELED',
      LogStatus.failed => 'FAILED',
    };

    try {
      await _firestore.collection('send_logs').doc(clientKey).set({
        'client_key': clientKey,
        'user_id': uid,
        'type': type == LogType.emergency ? 'EMERGENCY' : 'MESSAGE',
        'text': text,
        'status': firestoreStatus,
        'occurred_at': Timestamp.fromDate(occurredAt),
        'received_at': FieldValue.serverTimestamp(),
      }).timeout(const Duration(seconds: 12));
      return true;
    } catch (_) {
      return false;
    }
  }

  SendLog _toSendLog(QueryDocumentSnapshot<Map<String, dynamic>> document) {
    final data = document.data();
    final type = data['type'] == 'EMERGENCY'
        ? LogType.emergency
        : LogType.message;
    final status = switch (data['status']) {
      'CANCELED' => LogStatus.canceled,
      'FAILED' => LogStatus.failed,
      'SENT' => LogStatus.sent,
      _ => LogStatus.requested,
    };
    final occurredAt = data['occurred_at'];
    final time = occurredAt is Timestamp
        ? occurredAt.toDate()
        : DateTime.tryParse('$occurredAt') ?? DateTime.now();

    return SendLog(
      time: time,
      type: type,
      status: status,
      text: data['text'] as String?,
    );
  }
}
