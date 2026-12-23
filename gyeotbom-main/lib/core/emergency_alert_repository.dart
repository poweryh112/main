import 'dart:io';
import 'dart:math';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';

class EmergencyAlertResult {
  const EmergencyAlertResult({
    required this.submittedCount,
    required this.mediaAttached,
  });
  final int submittedCount;
  final bool mediaAttached;
}

class EmergencyAlertRepository {
  EmergencyAlertRepository({
    FirebaseStorage? storage,
    FirebaseFunctions? functions,
  }) : _storage = storage ?? FirebaseStorage.instance,
       _functions =
           functions ??
           FirebaseFunctions.instanceFor(region: 'asia-northeast3');

  final FirebaseStorage _storage;
  final FirebaseFunctions _functions;

  Future<EmergencyAlertResult> send({
    required DateTime occurredAt,
    required String signal,
    String? imagePath,
    required bool mediaRequested,
  }) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) throw StateError('휴대폰 인증 후 이용해 주세요.');
    final eventId = List<int>.generate(
      24,
      (_) => Random.secure().nextInt(256),
    ).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
    String? storagePath;
    if (imagePath != null) {
      final file = File(imagePath);
      try {
        if (await file.exists()) {
          final path = 'emergency_media/$uid/$eventId.jpg';
          await _storage
              .ref(path)
              .putFile(
                file,
                SettableMetadata(
                  contentType: 'image/jpeg',
                  cacheControl: 'no-store',
                ),
              );
          storagePath = path;
        }
      } catch (_) {
        // Continue with text-only dispatch if the optional photo upload fails.
      } finally {
        try {
          if (await file.exists()) await file.delete();
        } catch (_) {}
      }
    }
    final callable = _functions.httpsCallable('sendEmergencyAlert');
    final result = await callable.call(<String, Object?>{
      'eventId': eventId,
      'storagePath': storagePath,
      'mediaRequested': mediaRequested,
      'signal': signal,
      'occurredAtMs': occurredAt.millisecondsSinceEpoch,
    });
    final data = Map<String, dynamic>.from(result.data as Map);
    return EmergencyAlertResult(
      submittedCount: (data['submittedCount'] as num?)?.toInt() ?? 0,
      mediaAttached: data['mediaAttached'] == true,
    );
  }
}
