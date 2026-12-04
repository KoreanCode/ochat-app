import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/ochat_models.dart';
import '../../core/session/ochat_session.dart';
import '../../core/widgets/action_dialogs.dart';
import '../../core/widgets/error_listener.dart';
import '../../core/widgets/option_sheet.dart';
import 'domain/share_models.dart';
import 'presentation/share_view_model.dart';

class SharePage extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = shareViewModelProvider((
      session: session,
      type: type,
      id: id,
    ));
    final state = ref.watch(provider);
    final model = ref.read(provider.notifier);
    listenForError(context, ref, provider, (s) => s.error, model.clearError);
    final settings = state.settings;
    final busy = state.busy;
    final canManage = state.canManage;
    final canOwn = state.canOwn;

    Future<void> invite() async {
      final users = await model.people();
      if (users == null || !context.mounted) return;
      final user = await pickOption<OchatUser>(
        context,
        options: users,
        label: (u) => u.displayName,
        subtitle: (u) => u.username,
      );
      if (user != null) await model.setUserRole(user.username, 'viewer');
    }

    const roles = shareRoleLabels;
    return Scaffold(
      appBar: AppBar(title: const Text('공유 설정')),
      body: settings == null
          ? Center(
              child: state.loadFailed
                  ? TextButton(
                      onPressed: model.load,
                      child: const Text('공유 설정을 불러오지 못했습니다. 다시 시도'),
                    )
                  : const CircularProgressIndicator(),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(name, style: Theme.of(context).textTheme.titleLarge),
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
                            model.setGeneralAccess(v);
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
                                  await model.transferOwner(user);
                                }
                              } else if (action == 'remove') {
                                if (await confirmAction(
                                  context,
                                  '이 사용자의 공유 권한을 제거할까요?',
                                )) {
                                  await model.removeUser(user);
                                }
                              } else {
                                await model.setUserRole(user, action);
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
