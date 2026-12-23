import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/models.dart';
import '../../core/send_repository.dart';
import '../../core/theme.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final SendRepository _repository = SendRepository();
  String filter = 'all';
  late final Stream<List<SendLog>>? _historyStream;

  @override
  void initState() {
    super.initState();
    _historyStream = appState.firebaseReady ? _repository.watchHistory() : null;
  }

  bool _matches(SendLog log) {
    if (filter == 'message') return log.type == LogType.message;
    if (filter == 'alert') return log.type == LogType.emergency;
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(title: const Text('이력')),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    _FilterChip(
                      label: '전체',
                      value: 'all',
                      selected: filter,
                      onSelected: (value) => setState(() => filter = value),
                    ),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label: '메시지',
                      value: 'message',
                      selected: filter,
                      onSelected: (value) => setState(() => filter = value),
                    ),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label: '응급',
                      value: 'alert',
                      selected: filter,
                      onSelected: (value) => setState(() => filter = value),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _historyStream == null
                    ? _buildItems(
                        appState.logs,
                        message: appState.firebaseError == null
                            ? 'Firebase에 연결되지 않았어요.'
                            : 'Firebase 연결 오류: ${appState.firebaseError}',
                        isError: true,
                      )
                    : StreamBuilder<List<SendLog>>(
                        stream: _historyStream,
                        builder: (context, snapshot) {
                          if (snapshot.hasError) {
                            final error = snapshot.error;
                            final message = error is FirebaseException &&
                                    error.code == 'permission-denied'
                                ? 'Firestore 읽기 권한이 없어요. 보안 규칙에서 본인 user_id의 send_logs 읽기를 허용해야 합니다.'
                                : 'Firebase 이력을 불러오지 못했어요: $error';
                            return _buildItems(
                              appState.logs,
                              message: message,
                              isError: true,
                            );
                          }

                          final items = snapshot.data ?? appState.logs;
                          if (snapshot.connectionState ==
                                  ConnectionState.waiting &&
                              snapshot.data == null &&
                              items.isEmpty) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }
                          return _buildItems(items);
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildItems(
    List<SendLog> source, {
    String? message,
    bool isError = false,
  }) {
    final items = source.where(_matches).toList()
      ..sort((a, b) => b.time.compareTo(a.time));
    return Column(
      children: [
        if (message != null)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isError ? kRedSoft : kMint,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              message,
              style: TextStyle(color: isError ? kRed : kInk),
            ),
          ),
        Expanded(
          child: items.isEmpty
              ? const Center(child: Text('아직 Firebase 이력이 없어요'))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: items.length,
                  itemBuilder: (context, i) => _LogTile(log: items[i]),
                ),
        ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.value,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final String value;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected == value,
      onSelected: (_) => onSelected(value),
    );
  }
}

class _LogTile extends StatelessWidget {
  const _LogTile({required this.log});

  final SendLog log;

  @override
  Widget build(BuildContext context) {
    Color dot = kGreen;
    if (log.status == LogStatus.canceled) {
      dot = kMuted;
    } else if (log.status == LogStatus.failed ||
        log.type == LogType.emergency) {
      dot = kRed;
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kMint,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  log.title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '${log.timeText} · ${log.statusText}',
                  style: const TextStyle(color: kMuted, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
