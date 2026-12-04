import 'package:flutter/material.dart';
import '../../core/data/user_repository.dart';
import '../../core/session/ochat_session.dart';
import '../../core/session/session_api.dart';
import '../../core/widgets/action_dialogs.dart';
import 'data/share_repository.dart';
import 'domain/share_models.dart';

class SharePage extends StatefulWidget {
  const SharePage({
    super.key,
    required this.session,
    required this.type,
    required this.id,
    required this.name,
  });
  final OchatSession session;
  final String type, id, name;
  @override
  State<SharePage> createState() => _SharePageState();
}

class _SharePageState extends State<SharePage> {
  ShareSettings? data;
  bool busy = false;
  String? error;
  late final _api = SessionApi(widget.session);
  late final _share = ShareRepository(_api, type: widget.type, id: widget.id);
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final result = await _share.load();
      if (mounted) {
        setState(() {
          data = result;
          error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = '공유 설정을 불러오지 못했습니다.');
    }
  }

  /// 변경 요청을 보내고 설정을 다시 불러온다. 진행 중에는 중복 요청을 막는다.
  Future<void> mutate(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
      await load();
    } catch (e) {
      if (mounted) showFailure(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> invite() async {
    try {
      final users = await UserRepository(_api).people();
      if (!mounted) return;
      final username = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (context) => SafeArea(
          top: false,
          child: ListView(
            children: [
              for (final user in users)
                ListTile(
                  title: Text(user.displayName),
                  subtitle: Text(user.username),
                  onTap: () => Navigator.pop(context, user.username),
                ),
            ],
          ),
        ),
      );
      if (username != null) {
        await mutate(() => _share.setUserRole(username, 'viewer'));
      }
    } catch (e) {
      if (mounted) showFailure(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = data;
    final canManage = settings?.canManage == true && !busy;
    final canOwn = settings?.canOwn == true && !busy;
    const roles = shareRoleLabels;
    return Scaffold(
      appBar: AppBar(title: const Text('공유 설정')),
      body: settings == null
          ? Center(
              child: error == null
                  ? const CircularProgressIndicator()
                  : TextButton(onPressed: load, child: Text('$error 다시 시도')),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  widget.name,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 24),
                const Text('일반 액세스'),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: settings.mode,
                  isExpanded: true,
                  items: const [
                    DropdownMenuItem(
                      value: 'inherit',
                      child: Text('상위 폴더와 동일'),
                    ),
                    DropdownMenuItem(
                      value: 'everyone-editor',
                      child: Text('전체 공개, 편집 가능'),
                    ),
                    DropdownMenuItem(
                      value: 'everyone-viewer',
                      child: Text('전체 공개, 보기만'),
                    ),
                    DropdownMenuItem(
                      value: 'restricted',
                      child: Text('초대된 사람만'),
                    ),
                  ],
                  onChanged: canManage
                      ? (v) {
                          if (v != null) {
                            mutate(() => _share.setGeneralAccess(v));
                          }
                        }
                      : null,
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    const Expanded(child: Text('액세스 권한이 있는 사용자')),
                    TextButton.icon(
                      onPressed: canManage ? invite : null,
                      icon: const Icon(Icons.person_add_outlined),
                      label: const Text('초대'),
                    ),
                  ],
                ),
                for (final entry in settings.direct)
                  ListTile(
                    title: Text(entry.label),
                    subtitle: Text(roles[entry.role] ?? entry.role),
                    trailing: !entry.isUser || entry.isOwner
                        ? null
                        : PopupMenuButton<String>(
                            enabled: canManage,
                            onSelected: (action) async {
                              final user = entry.principalId;
                              if (user == null) return;
                              if (action == 'owner') {
                                if (await confirmAction(
                                  context,
                                  '소유권을 이전할까요? 이전 후에는 소유자 권한을 잃습니다.',
                                )) {
                                  await mutate(
                                    () => _share.transferOwner(user),
                                  );
                                }
                              } else if (action == 'remove') {
                                if (await confirmAction(
                                  context,
                                  '이 사용자의 공유 권한을 제거할까요?',
                                )) {
                                  await mutate(() => _share.removeUser(user));
                                }
                              } else {
                                await mutate(
                                  () => _share.setUserRole(user, action),
                                );
                              }
                            },
                            itemBuilder: (_) => [
                              const PopupMenuItem(
                                value: 'viewer',
                                child: Text('뷰어'),
                              ),
                              const PopupMenuItem(
                                value: 'editor',
                                child: Text('편집자'),
                              ),
                              if (canOwn)
                                const PopupMenuItem(
                                  value: 'owner',
                                  child: Text('소유권 이전'),
                                ),
                              const PopupMenuItem(
                                value: 'remove',
                                child: Text('액세스 제거'),
                              ),
                            ],
                          ),
                  ),
                if (settings.inherited.isNotEmpty) ...[
                  const Divider(),
                  const Text('상위 폴더에서 상속된 권한'),
                  for (final entry in settings.inherited)
                    ListTile(
                      title: Text(entry.label),
                      subtitle: Text(roles[entry.role] ?? '뷰어'),
                    ),
                ],
                if (!canManage && !busy)
                  const Padding(
                    padding: EdgeInsets.only(top: 16),
                    child: Text('공유 설정은 이 항목의 소유자가 변경할 수 있습니다.'),
                  ),
                if (busy) const LinearProgressIndicator(),
              ],
            ),
    );
  }
}
