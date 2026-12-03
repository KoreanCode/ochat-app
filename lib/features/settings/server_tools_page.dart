import 'package:flutter/material.dart';
import '../../core/session/ochat_session.dart';
import '../../core/widgets/action_dialogs.dart';

class ServerToolsPage extends StatefulWidget {
  const ServerToolsPage({super.key, required this.session});
  final OchatSession session;
  @override
  State<ServerToolsPage> createState() => _ServerToolsPageState();
}

class _ServerToolsPageState extends State<ServerToolsPage> {
  final Map<String, String> statuses = {};
  bool busy = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() => busy = true);
    for (final e in const {
      '/api/health': '서버 연결',
      '/api/ai/status': 'AI 비서',
      '/api/server-code': '서버 코드',
      '/.well-known/ochat-push.json': '알림 공개키',
    }.entries) {
      try {
        final d = await widget.session.api.request(
          widget.session.serverUrl!,
          e.key,
        );
        statuses[e.value] = e.key == '/api/ai/status'
            ? (d['available'] == true ? '${d['provider']} 사용 가능' : '서버에서 설정 필요')
            : e.key == '/api/server-code'
            ? (d['code']?.toString().isNotEmpty == true
                  ? d['code'].toString()
                  : '사용하지 않음')
            : '정상';
      } catch (_) {
        statuses[e.value] = '확인 불가';
      }
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('서버 기능 상태')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final e in statuses.entries)
          ListTile(title: Text(e.key), subtitle: Text(e.value)),
        if (busy) const LinearProgressIndicator(),
        OutlinedButton(
          onPressed: busy ? null : load,
          child: const Text('상태 새로고침'),
        ),
        OutlinedButton(
          onPressed: busy
              ? null
              : () async {
                  try {
                    await widget.session.api.request(
                      widget.session.serverUrl!,
                      '/api/ai/refresh',
                      method: 'POST',
                    );
                    await load();
                  } catch (e) {
                    if (context.mounted) showFailure(context, e);
                  }
                },
          child: const Text('AI 재검사'),
        ),
      ],
    ),
  );
}
