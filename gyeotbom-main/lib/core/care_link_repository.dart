import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class CareLinkRepository {
  CareLinkRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _db = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;
  static const _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  Future<String> createInvite(String guardianPhone) async {
    final user = _auth.currentUser;
    if (user == null || user.phoneNumber == null) {
      throw StateError('휴대폰 인증 후 이용해 주세요.');
    }
    final random = Random.secure();
    final code = List.generate(
      8,
      (_) => _alphabet[random.nextInt(_alphabet.length)],
    ).join();
    await _db.collection('guardian_invites').doc(code).set({
      'created_by': user.uid,
      'creator_phone': user.phoneNumber,
      'target_phone': guardianPhone,
      'status': 'PENDING',
      'created_at': FieldValue.serverTimestamp(),
      'expires_at': Timestamp.fromDate(
        DateTime.now().add(const Duration(hours: 24)),
      ),
    });
    return code;
  }

  Future<void> acceptInvite(String code) async {
    final guardian = _auth.currentUser;
    if (guardian == null || guardian.phoneNumber == null) {
      throw StateError('보호자 휴대폰 인증이 필요해요.');
    }
    final inviteRef = _db
        .collection('guardian_invites')
        .doc(code.trim().toUpperCase());
    await _db.runTransaction((transaction) async {
      final inviteSnapshot = await transaction.get(inviteRef);
      if (!inviteSnapshot.exists) throw StateError('초대 코드를 찾을 수 없어요.');
      final invite = inviteSnapshot.data()!;
      if (invite['status'] != 'PENDING') {
        throw StateError('이미 사용된 초대 코드예요.');
      }
      final expiresAt = invite['expires_at'] as Timestamp?;
      if (expiresAt == null || expiresAt.toDate().isBefore(DateTime.now())) {
        throw StateError('초대 코드가 만료됐어요. 새 초대를 요청해 주세요.');
      }
      if (invite['target_phone'] != guardian.phoneNumber) {
        throw StateError('초대받은 전화번호와 인증된 번호가 다릅니다.');
      }
      if (invite['created_by'] == guardian.uid) {
        throw StateError('본인 계정에는 연결할 수 없어요.');
      }
      final userUid = invite['created_by'] as String;
      final linkRef = _db
          .collection('care_links')
          .doc('${userUid}_${guardian.uid}');
      transaction.set(linkRef, {
        'user_uid': userUid,
        'guardian_uid': guardian.uid,
        'user_phone': invite['creator_phone'],
        'guardian_phone': guardian.phoneNumber,
        'invite_code': inviteRef.id,
        'status': 'ACTIVE',
        'created_at': FieldValue.serverTimestamp(),
      });
      transaction.update(inviteRef, {
        'status': 'ACCEPTED',
        'accepted_by': guardian.uid,
        'accepted_at': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<List<Map<String, dynamic>>> listLinks() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return [];
    final own = await _db
        .collection('care_links')
        .where('user_uid', isEqualTo: uid)
        .get();
    final received = await _db
        .collection('care_links')
        .where('guardian_uid', isEqualTo: uid)
        .get();
    final combined = <String, Map<String, dynamic>>{};
    for (final doc in [...own.docs, ...received.docs]) {
      combined[doc.id] = {'id': doc.id, ...doc.data()};
    }
    return combined.values.toList();
  }
}
