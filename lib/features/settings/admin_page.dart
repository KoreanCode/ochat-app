import 'package:flutter/material.dart';
import '../../core/session/ochat_session.dart';
import '../../core/widgets/action_dialogs.dart';

class AdminPage extends StatefulWidget {
  const AdminPage({super.key, required this.session});
  final OchatSession session;
  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  List<dynamic> users = [], logs = [], channels = [];
  Map<String, dynamic> storage = {};
  String storageUser = '';
  bool busy = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<Map<String, dynamic>> get(String path) =>
      widget.session.api.request(widget.session.serverUrl!, path);
  Future<void> load() async {
    setState(() => busy = true);
    try {
      users = (await get('/api/admin/users'))['users'] ?? [];
      logs = (await get('/api/admin/audit-logs'))['logs'] ?? [];
      channels = (await get('/api/channels'))['channels'] ?? [];
      storage = Map<String, dynamic>.from(
        (await get(
              '/api/admin/storage${storageUser.isEmpty ? '' : '?username=${Uri.encodeComponent(storageUser)}'}',
            ))['storage'] ??
            {},
      );
    } catch (e) {
      if (mounted) showFailure(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> mutate(
    String path,
    String method, [
    Map<String, dynamic>? body,
  ]) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await widget.session.api.request(
        widget.session.serverUrl!,
        path,
        method: method,
        body: body,
      );
      await load();
    } catch (e) {
      if (mounted) showFailure(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> create() async {
    final name = await promptText(context, '사용자 아이디');
    if (name == null || !mounted) return;
    final display = await promptText(context, '표시 이름');
    if (display == null || !mounted) return;
    final password = await promptText(
      context,
      '초기 비밀번호 (8자 이상 영문·숫자)',
      secret: true,
    );
    if (password == null) return;
    await mutate('/api/admin/create-user', 'POST', {
      'username': name,
      'displayName': display,
      'password': password,
      'role': 'user',
    });
  }

  String bytes(dynamic n) =>
      '${((n as num? ?? 0) / 1024 / 1024).toStringAsFixed(1)} MB';
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('관리자'),
      actions: [
        IconButton(
          onPressed: busy ? null : load,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (busy) const LinearProgressIndicator(),
        ExpansionTile(
          initiallyExpanded: true,
          title: const Text('사용자 관리'),
          children: [
            TextButton.icon(
              onPressed: busy ? null : create,
              icon: const Icon(Icons.person_add_outlined),
              label: const Text('사용자 추가'),
            ),
            for (final u in users)
              ListTile(
                title: Text((u['displayName'] ?? u['username']).toString()),
                subtitle: Text('${u['username']} · ${u['role']}'),
                trailing: PopupMenuButton<String>(
                  enabled: !busy,
                  onSelected: (action) async {
                    final path =
                        '/api/admin/users/${Uri.encodeComponent(u['username'].toString())}';
                    if (action == 'reset') {
                      final value = await promptText(
                        context,
                        '새 비밀번호',
                        secret: true,
                      );
                      if (value != null) {
                        await mutate('$path/reset-password', 'POST', {
                          'newPassword': value,
                        });
                      }
                    } else if (action == 'delete') {
                      if (await confirmAction(context, '이 계정을 삭제할까요?')) {
                        await mutate(path, 'DELETE');
                      }
                    } else if (action == 'kick') {
                      if (await confirmAction(context, '접속을 종료할까요?')) {
                        await mutate(
                          '/api/admin/kick/${Uri.encodeComponent(u['username'].toString())}',
                          'POST',
                        );
                      }
                    } else {
                      if (await confirmAction(context, '사용자 역할을 변경할까요?')) {
                        await mutate('$path/role', 'PUT', {'role': action});
                      }
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'reset',
                      child: Text('비밀번호 초기화'),
                    ),
                    const PopupMenuItem(
                      value: 'user',
                      child: Text('일반 사용자로 변경'),
                    ),
                    const PopupMenuItem(
                      value: 'sub-master',
                      child: Text('부관리자로 변경'),
                    ),
                    const PopupMenuItem(value: 'kick', child: Text('접속 종료')),
                    const PopupMenuItem(value: 'delete', child: Text('계정 삭제')),
                  ],
                ),
              ),
          ],
        ),
        ExpansionTile(
          title: const Text('저장공간'),
          children: [
            DropdownButton<String>(
              isExpanded: true,
              value: storageUser,
              items: [
                const DropdownMenuItem(value: '', child: Text('서버 전체')),
                for (final u in users)
                  DropdownMenuItem(
                    value: u['username'].toString(),
                    child: Text((u['displayName'] ?? u['username']).toString()),
                  ),
              ],
              onChanged: (v) {
                storageUser = v ?? '';
                load();
              },
            ),
            ListTile(
              title: const Text('채팅 첨부'),
              trailing: Text(bytes(storage['usage']?['chatBytes'])),
            ),
            ListTile(
              title: const Text('파일함'),
              trailing: Text(bytes(storage['usage']?['driveBytes'])),
            ),
            ListTile(
              title: const Text('서버 디스크 사용'),
              trailing: Text(bytes(storage['actualHostBytes'])),
            ),
            ListTile(
              title: const Text('남은 공간'),
              trailing: Text(
                storage['availableDiskBytes'] == null
                    ? '확인 불가'
                    : bytes(storage['availableDiskBytes']),
              ),
            ),
          ],
        ),
        ExpansionTile(
          title: const Text('채널 관리'),
          children: [
            for (final c in channels)
              ListTile(
                title: Text(c['name'].toString()),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    if (await confirmAction(context, '채널을 삭제할까요?')) {
                      await mutate(
                        '/api/admin/channels/${Uri.encodeComponent(c['id'].toString())}',
                        'DELETE',
                      );
                    }
                  },
                ),
              ),
          ],
        ),
        ExpansionTile(
          title: const Text('감사 로그'),
          children: [
            for (final log in logs)
              ListTile(
                title: Text(
                  '${log['action']} · ${log['actorDisplayName'] ?? log['actorUsername']}',
                ),
                subtitle: Text(
                  '${log['createdAt']} · ${log['targetId'] ?? ''}',
                ),
              ),
          ],
        ),
      ],
    ),
  );
}
