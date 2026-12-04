import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/session/ochat_session.dart';
import '../../core/widgets/action_dialogs.dart';
import 'presentation/admin_view_model.dart';

class AdminPage extends ConsumerStatefulWidget {
  const AdminPage({super.key, required this.session});
  final OchatSession session;
  @override
  ConsumerState<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends ConsumerState<AdminPage> {
  AdminViewModel get model =>
      ref.read(adminViewModelProvider(widget.session).notifier);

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
    await model.createUser(
      username: name,
      displayName: display,
      password: password,
    );
  }

  String bytes(int n) => '${(n / 1024 / 1024).toStringAsFixed(1)} MB';
  @override
  Widget build(BuildContext context) {
    final provider = adminViewModelProvider(widget.session);
    final state = ref.watch(provider);
    ref.listen(provider.select((s) => s.error), (_, error) {
      if (error == null) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error)));
      model.clearError();
    });
    final busy = state.busy;
    final storage = state.storage;
    return Scaffold(
      appBar: AppBar(
        title: const Text('관리자'),
        actions: [
          IconButton(
            onPressed: busy ? null : model.refresh,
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
              for (final u in state.users)
                ListTile(
                  title: Text(u.displayName),
                  subtitle: Text('${u.username} · ${u.role}'),
                  trailing: PopupMenuButton<String>(
                    enabled: !busy,
                    onSelected: (action) async {
                      if (action == 'reset') {
                        final value = await promptText(
                          context,
                          '새 비밀번호',
                          secret: true,
                        );
                        if (value != null) {
                          await model.resetPassword(u, value);
                        }
                      } else if (action == 'delete') {
                        if (await confirmAction(context, '이 계정을 삭제할까요?')) {
                          await model.deleteUser(u);
                        }
                      } else if (action == 'kick') {
                        if (await confirmAction(context, '접속을 종료할까요?')) {
                          await model.kick(u);
                        }
                      } else {
                        if (await confirmAction(context, '사용자 역할을 변경할까요?')) {
                          await model.changeRole(u, action);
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
                      const PopupMenuItem(
                        value: 'delete',
                        child: Text('계정 삭제'),
                      ),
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
                value: state.storageUser,
                items: [
                  const DropdownMenuItem(value: '', child: Text('서버 전체')),
                  for (final u in state.users)
                    DropdownMenuItem(
                      value: u.username,
                      child: Text(u.displayName),
                    ),
                ],
                onChanged: (v) => model.selectStorageUser(v ?? ''),
              ),
              ListTile(
                title: const Text('채팅 첨부'),
                trailing: Text(bytes(storage.chatBytes)),
              ),
              ListTile(
                title: const Text('파일함'),
                trailing: Text(bytes(storage.driveBytes)),
              ),
              ListTile(
                title: const Text('서버 디스크 사용'),
                trailing: Text(bytes(storage.actualHostBytes)),
              ),
              ListTile(
                title: const Text('남은 공간'),
                trailing: Text(
                  storage.availableDiskBytes == null
                      ? '확인 불가'
                      : bytes(storage.availableDiskBytes!),
                ),
              ),
            ],
          ),
          ExpansionTile(
            title: const Text('채널 관리'),
            children: [
              for (final c in state.channels)
                ListTile(
                  title: Text(c.name),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      if (await confirmAction(context, '채널을 삭제할까요?')) {
                        await model.deleteChannel(c);
                      }
                    },
                  ),
                ),
            ],
          ),
          ExpansionTile(
            title: const Text('감사 로그'),
            children: [
              for (final log in state.logs)
                ListTile(
                  title: Text('${log.action} · ${log.actorLabel}'),
                  subtitle: Text('${log.createdAt} · ${log.targetId ?? ''}'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
