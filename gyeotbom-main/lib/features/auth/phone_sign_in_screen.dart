import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

class PhoneSignInScreen extends StatefulWidget {
  const PhoneSignInScreen({super.key});

  @override
  State<PhoneSignInScreen> createState() => _PhoneSignInScreenState();
}

class _PhoneSignInScreenState extends State<PhoneSignInScreen> {
  final _phone = TextEditingController();
  final _code = TextEditingController();
  String? _verificationId;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    final phone = _phone.text.trim().replaceAll(RegExp(r'[\s-]'), '');
    if (!RegExp(r'^\+\d{8,15}$').hasMatch(phone)) {
      setState(() => _error = '국가번호를 포함해 입력해 주세요. 예: +821012345678');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: phone,
        verificationCompleted: (credential) async {
          await FirebaseAuth.instance.signInWithCredential(credential);
        },
        verificationFailed: (exception) {
          if (mounted) setState(() => _error = _authMessage(exception));
        },
        codeSent: (verificationId, _) {
          if (mounted) setState(() => _verificationId = verificationId);
        },
        codeAutoRetrievalTimeout: (verificationId) {
          if (mounted) setState(() => _verificationId = verificationId);
        },
      );
    } on FirebaseAuthException catch (exception) {
      setState(() => _error = _authMessage(exception));
    } catch (exception) {
      setState(() => _error = '인증 문자를 요청하지 못했어요: $exception');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verifyCode() async {
    final verificationId = _verificationId;
    if (verificationId == null || _code.text.trim().length < 6) {
      setState(() => _error = '문자로 받은 6자리 인증번호를 입력해 주세요.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: _code.text.trim(),
      );
      await FirebaseAuth.instance.signInWithCredential(credential);
    } on FirebaseAuthException catch (exception) {
      setState(() => _error = _authMessage(exception));
    } catch (exception) {
      setState(() => _error = '인증에 실패했어요: $exception');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _authMessage(FirebaseAuthException error) => switch (error.code) {
    'invalid-phone-number' => '전화번호 형식을 확인해 주세요.',
    'invalid-verification-code' => '인증번호가 올바르지 않아요.',
    'too-many-requests' => '요청이 많아요. 잠시 후 다시 시도해 주세요.',
    'operation-not-allowed' => 'Firebase Console에서 전화번호 로그인을 사용 설정해 주세요.',
    'quota-exceeded' => 'Firebase SMS 인증 한도에 도달했어요.',
    _ => '${error.message ?? '인증에 실패했어요.'} (${error.code})',
  };

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('휴대폰 본인 인증')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            '전화번호로 안전하게 시작해요',
            style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text('인증된 번호는 계정 구분과 보호자 연결에 사용됩니다. 국가번호를 포함해 입력해 주세요.'),
          const SizedBox(height: 20),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: '휴대폰 번호',
              hintText: '+821012345678',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 54,
            child: OutlinedButton(
              onPressed: _busy ? null : _sendCode,
              child: const Text('인증번호 받기'),
            ),
          ),
          if (_verificationId != null) ...[
            const SizedBox(height: 16),
            TextField(
              controller: _code,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(
                labelText: '문자 인증번호',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 54,
              child: FilledButton(
                onPressed: _busy ? null : _verifyCode,
                child: const Text('인증하고 시작'),
              ),
            ),
          ],
          if (_busy)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_error!, style: const TextStyle(color: Colors.red)),
            ),
        ],
      ),
    ),
  );
}
