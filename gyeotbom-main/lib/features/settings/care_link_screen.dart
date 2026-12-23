import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/care_link_repository.dart';

class CareLinkScreen extends StatefulWidget {
  const CareLinkScreen({super.key});

  @override
  State<CareLinkScreen> createState() => _CareLinkScreenState();
}

class _CareLinkScreenState extends State<CareLinkScreen> {
  final _phone = TextEditingController();
  final _code = TextEditingController();
  final _repository = CareLinkRepository();
  bool _busy = false;
  List<Map<String, dynamic>> _links = [];

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final links = await _repository.listLinks();
      if (mounted) setState(() => _links = links);
    } catch (error) {
      if (mounted) {
        _message('연결 정보를 불러오지 못했어요: $error');
      }
    }
  }

  Future<void> _invite() async {
    final phone = _phone.text.trim().replaceAll(RegExp(r'[\s-]'), '');
    if (!RegExp(r'^\+\d{8,15}$').hasMatch(phone)) {
      _message('국가번호를 포함한 휴대폰 번호를 입력해 주세요. 예: +821012345678');
      return;
    }
    setState(() => _busy = true);
    try {
      final code = await _repository.createInvite(phone);
      final uri = Uri(
        scheme: 'sms',
        path: phone,
        queryParameters: {
          'body':
              '곁봄 보호자 연결 초대입니다. 앱을 설치하고 본인 휴대폰 인증 후 설정 > 보호자 연결에서 코드 $code 를 입력해 주세요. 초대는 24시간 후 만료됩니다.',
        },
      );
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        _message('초대 코드 $code 를 만들었어요. 문자 앱을 열 수 없어 코드를 직접 전달해 주세요.');
      } else {
        _message('문자 앱에서 받는 사람과 내용을 확인한 뒤 전송해 주세요.');
      }
    } catch (error) {
      _message('초대를 만들지 못했어요: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _accept() async {
    setState(() => _busy = true);
    try {
      await _repository.acceptInvite(_code.text);
      _code.clear();
      await _refresh();
      _message('보호자 연결을 완료했어요.');
    } catch (error) {
      _message('연결하지 못했어요: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _message(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    return Scaffold(
      appBar: AppBar(title: const Text('보호자 연결')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            '보호자에게 문자 초대 보내기',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          const Text('보호자 번호를 입력하면 문자 앱이 열립니다. 내용을 확인하고 직접 전송해 주세요.'),
          const SizedBox(height: 12),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: '보호자 휴대폰 번호',
              hintText: '+821012345678',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: _busy ? null : _invite,
              child: const Text('문자로 초대하기'),
            ),
          ),
          const Divider(height: 32),
          const Text(
            '초대 코드로 연결하기',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          const Text('초대받은 보호자가 본인 휴대폰으로 인증한 뒤 코드를 입력합니다.'),
          const SizedBox(height: 12),
          TextField(
            controller: _code,
            textCapitalization: TextCapitalization.characters,
            maxLength: 8,
            decoration: const InputDecoration(
              labelText: '초대 코드',
              border: OutlineInputBorder(),
            ),
          ),
          SizedBox(
            height: 52,
            child: OutlinedButton(
              onPressed: _busy ? null : _accept,
              child: const Text('초대 수락'),
            ),
          ),
          const Divider(height: 32),
          const Text(
            '연결된 계정',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          if (_links.isEmpty)
            const ListTile(title: Text('연결된 보호자 또는 사용자가 없습니다.')),
          for (final link in _links)
            ListTile(
              leading: const Icon(Icons.link),
              title: Text(
                link['user_uid'] == currentUid ? '보호자와 연결됨' : '돌봄 사용자와 연결됨',
              ),
              subtitle: Text(
                link['user_uid'] == currentUid
                    ? '${link['guardian_phone'] ?? ''}'
                    : '${link['user_phone'] ?? ''}',
              ),
            ),
          if (_busy) const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }
}
