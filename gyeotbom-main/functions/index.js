'use strict';

const { randomBytes, createHash } = require('node:crypto');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore, Timestamp, FieldValue } = require('firebase-admin/firestore');
const { getStorage } = require('firebase-admin/storage');
const { setGlobalOptions } = require('firebase-functions/v2');
const { onCall, onRequest, HttpsError } = require('firebase-functions/v2/https');
const { onSchedule } = require('firebase-functions/v2/scheduler');
const { defineSecret } = require('firebase-functions/params');
const logger = require('firebase-functions/logger');
const twilio = require('twilio');

const REGION = 'asia-northeast3';
const MAX_IMAGE_BYTES = 5 * 1024 * 1024;
const ACCESS_LINK_MINUTES = 10;
const MEDIA_RETENTION_HOURS = 24;

initializeApp();
setGlobalOptions({ region: REGION, maxInstances: 10 });

const accountSid = defineSecret('TWILIO_ACCOUNT_SID');
const authToken = defineSecret('TWILIO_AUTH_TOKEN');
const fromNumber = defineSecret('TWILIO_FROM_NUMBER');

const db = getFirestore();
const bucket = getStorage().bucket();

function hashToken(token) {
  return createHash('sha256').update(token).digest('hex');
}

function formatKoreanTime(value) {
  return new Intl.DateTimeFormat('ko-KR', {
    timeZone: 'Asia/Seoul',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
    hourCycle: 'h23',
  }).format(value);
}

function emergencyMessage({ occurredAt, signal, mediaUrl, mediaRequested }) {
  const lines = [
    '[곁봄 응급 알림]',
    `감지 시각: ${formatKoreanTime(occurredAt)}`,
    `감지 신호: ${signal}`,
  ];
  if (mediaUrl) {
    lines.push(`응급 사진 확인(링크 10분 유효): ${mediaUrl}`);
    lines.push('사진 링크는 10분 유효하며, 사진은 24시간 후 접근이 차단되고 정기 삭제됩니다.');
  } else if (mediaRequested) {
    lines.push('응급 사진을 저장하지 못해 문자만 전달합니다.');
  }
  lines.push('곁봄은 119에 자동 신고하지 않습니다. 상황 확인 후 필요하면 119에 신고해 주세요.');
  return lines.join('\n');
}

exports.sendEmergencyAlert = onCall(
  { secrets: [accountSid, authToken, fromNumber], timeoutSeconds: 60 },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError('unauthenticated', '휴대폰 인증 후 이용해 주세요.');
    }
    const userUid = request.auth.uid;
    const data = request.data || {};
    const eventId = String(data.eventId || '');
    if (!/^[A-Za-z0-9_-]{12,80}$/.test(eventId)) {
      throw new HttpsError('invalid-argument', '응급 기록 번호가 올바르지 않습니다.');
    }
    const signal = String(data.signal || '응급 신호').slice(0, 40);
    const occurredAtMs = Number(data.occurredAtMs);
    const occurredAt = Number.isFinite(occurredAtMs)
      ? new Date(occurredAtMs)
      : new Date();
    if (Number.isNaN(occurredAt.getTime()) || Math.abs(Date.now() - occurredAt.getTime()) > 10 * 60 * 1000) {
      throw new HttpsError('invalid-argument', '응급 감지 시각을 확인할 수 없습니다.');
    }

    const links = await db.collection('care_links')
      .where('user_uid', '==', userUid)
      .where('status', '==', 'ACTIVE')
      .get();
    const guardians = links.docs
      .map((doc) => ({ id: doc.id, ...doc.data() }))
      .filter((link) => link.guardian_uid && /^\+\d{8,15}$/.test(link.guardian_phone || ''));
    if (guardians.length === 0) {
      throw new HttpsError('failed-precondition', '연결된 보호자가 없거나 보호자 번호가 확인되지 않습니다.');
    }

    const expectedPath = `emergency_media/${userUid}/${eventId}.jpg`;
    const storagePath = data.storagePath ? String(data.storagePath) : null;
    if (storagePath && storagePath !== expectedPath) {
      throw new HttpsError('permission-denied', '응급 사진 경로가 사용자 계정과 일치하지 않습니다.');
    }
    let hasMedia = false;
    if (storagePath) {
      const file = bucket.file(storagePath);
      const [exists] = await file.exists();
      if (!exists) throw new HttpsError('not-found', '업로드한 응급 사진을 찾을 수 없습니다.');
      const [metadata] = await file.getMetadata();
      if (metadata.contentType !== 'image/jpeg' || Number(metadata.size) > MAX_IMAGE_BYTES) {
        throw new HttpsError('invalid-argument', '응급 사진 형식 또는 용량이 허용 범위를 벗어났습니다.');
      }
      hasMedia = true;
    }

    const expiresAt = new Date(Date.now() + ACCESS_LINK_MINUTES * 60 * 1000);
    const mediaExpiresAt = new Date(Date.now() + MEDIA_RETENTION_HOURS * 60 * 60 * 1000);
    const eventRef = db.collection('emergency_events').doc(eventId);
    await eventRef.create({
      user_uid: userUid,
      guardian_uids: guardians.map((link) => link.guardian_uid),
      signal,
      occurred_at: Timestamp.fromDate(occurredAt),
      media_type: hasMedia ? 'image/jpeg' : null,
      storage_path: hasMedia ? storagePath : null,
      status: 'SENDING',
      created_at: FieldValue.serverTimestamp(),
      expires_at: Timestamp.fromDate(mediaExpiresAt),
    });

    const client = twilio(accountSid.value(), authToken.value());
    const projectId = process.env.GCLOUD_PROJECT || process.env.GCP_PROJECT;
    const baseUrl = `https://${REGION}-${projectId}.cloudfunctions.net/viewEmergencyMedia`;
    const outcomes = await Promise.all(guardians.map(async (guardian) => {
      let mediaUrl = null;
      if (hasMedia) {
        const rawToken = randomBytes(32).toString('base64url');
        const tokenHash = hashToken(rawToken);
        await db.collection('emergency_media_access').doc(tokenHash).create({
          event_id: eventId,
          user_uid: userUid,
          guardian_uid: guardian.guardian_uid,
          care_link_id: guardian.id,
          token_hash: tokenHash,
          created_at: FieldValue.serverTimestamp(),
          expires_at: Timestamp.fromDate(expiresAt),
        });
        const link = new URL(baseUrl);
        link.searchParams.set('eventId', eventId);
        link.searchParams.set('token', rawToken);
        mediaUrl = link.toString();
      }

      try {
        const result = await client.messages.create({
          to: guardian.guardian_phone,
          from: fromNumber.value(),
          body: emergencyMessage({ occurredAt, signal, mediaUrl, mediaRequested: Boolean(data.mediaRequested) }),
        });
        return { guardian_uid: guardian.guardian_uid, status: 'SUBMITTED', message_sid: result.sid };
      } catch (error) {
        logger.error('Emergency SMS provider request failed', {
          eventId,
          guardianUid: guardian.guardian_uid,
          providerCode: error.code || 'unknown',
        });
        return { guardian_uid: guardian.guardian_uid, status: 'FAILED' };
      }
    }));

    const submittedCount = outcomes.filter((item) => item.status === 'SUBMITTED').length;
    await eventRef.update({
      status: submittedCount > 0 ? 'SUBMITTED' : 'FAILED',
      sms_submitted_count: submittedCount,
      sms_recipient_count: guardians.length,
      sms_results: outcomes,
      updated_at: FieldValue.serverTimestamp(),
    });
    if (submittedCount === 0) {
      throw new HttpsError('unavailable', '보호자 문자 발송 요청에 실패했습니다. 연결과 문자 발송 서비스 설정을 확인해 주세요.');
    }
    return {
      eventId,
      submittedCount,
      guardianCount: guardians.length,
      mediaAttached: hasMedia,
      mediaExpiresAt: mediaExpiresAt.toISOString(),
    };
  },
);

exports.viewEmergencyMedia = onRequest(
  { invoker: 'public', timeoutSeconds: 30 },
  async (request, response) => {
    response.set('Cache-Control', 'no-store, max-age=0');
    response.set('Referrer-Policy', 'no-referrer');
    if (request.method !== 'GET') {
      response.status(405).send('Method not allowed.');
      return;
    }
    const eventId = String(request.query.eventId || '');
    const token = String(request.query.token || '');
    if (!/^[A-Za-z0-9_-]{12,80}$/.test(eventId) || token.length < 40 || token.length > 100) {
      response.status(404).send('This emergency photo link is invalid or expired.');
      return;
    }
    try {
      const accessRef = db.collection('emergency_media_access').doc(hashToken(token));
      const accessSnapshot = await accessRef.get();
      if (!accessSnapshot.exists) {
        response.status(404).send('This emergency photo link is invalid or expired.');
        return;
      }
      const access = accessSnapshot.data();
      if (access.event_id !== eventId || access.expires_at.toDate() <= new Date()) {
        response.status(410).send('This emergency photo link has expired.');
        return;
      }
      const linkSnapshot = await db.collection('care_links').doc(access.care_link_id).get();
      if (!linkSnapshot.exists || linkSnapshot.data().status !== 'ACTIVE') {
        response.status(403).send('This caregiver connection is no longer active.');
        return;
      }
      const eventSnapshot = await db.collection('emergency_events').doc(eventId).get();
      if (!eventSnapshot.exists || eventSnapshot.data().expires_at.toDate() <= new Date()) {
        response.status(410).send('The emergency photo has been deleted.');
        return;
      }
      const storagePath = eventSnapshot.data().storage_path;
      if (!storagePath) {
        response.status(404).send('No emergency photo is available.');
        return;
      }
      const [signedUrl] = await bucket.file(storagePath).getSignedUrl({
        version: 'v4',
        action: 'read',
        expires: Date.now() + 60 * 1000,
        responseDisposition: 'inline',
      });
      response.redirect(302, signedUrl);
    } catch (error) {
      logger.error('Emergency media link could not be served', { eventId });
      response.status(500).send('The emergency photo is temporarily unavailable.');
    }
  },
);

exports.deleteExpiredEmergencyMedia = onSchedule(
  { schedule: 'every 60 minutes', timeZone: 'Asia/Seoul', timeoutSeconds: 300 },
  async () => {
    const expired = await db.collection('emergency_events')
      .where('expires_at', '<=', Timestamp.now())
      .limit(100)
      .get();
    for (const eventDoc of expired.docs) {
      const data = eventDoc.data();
      if (data.storage_path) {
        await bucket.file(data.storage_path).delete({ ignoreNotFound: true });
      }
      const accessDocs = await db.collection('emergency_media_access')
        .where('event_id', '==', eventDoc.id)
        .get();
      const batch = db.batch();
      for (const accessDoc of accessDocs.docs) batch.delete(accessDoc.ref);
      batch.delete(eventDoc.ref);
      await batch.commit();
    }
  },
);
