import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/ochat_models.dart';
import '../../core/session/ochat_session.dart';
import '../../core/widgets/action_dialogs.dart';
import '../../core/widgets/error_listener.dart';
import '../../core/widgets/option_sheet.dart';
import 'presentation/channel_directory_view_model.dart';
import 'presentation/channel_settings_view_model.dart';
import 'presentation/chat_view_model.dart';

class ChannelSettingsPage extends ConsumerWidget {
  const ChannelSettingsPage({
    super.key,
    required this.session,
    required this.channel,
  });
  final OchatSession session;
  final OchatChannel channel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = channelSettingsViewModelProvider((
      session: session,
      channelId: channel.id,
      isPrivate: channel.isPrivate,
    ));
    final state = ref.watch(provider);
    final model = ref.read(provider.notifier);
    listenForError(context, ref, provider, (s) => s.error, model.clearError);
    // await 뒤에도 쓰도록 명령 대상은 미리 잡아 둔다.
    final chat = ref.read(chatViewModelProvider(session).notifier);
    final me = session.user?.username;
    final owner = model.isOwner;
    final busy = state.busy;

    Future<void> invite() async {
      final users = await model.inviteCandidates();
      if (users == null || !context.mounted) return;
      final user = await pickOption<OchatUser>(
        context,
        options: users,
        label: (u) => u.displayName,
      );
      if (user != null) await model.invite(user.username);
    }

    return Scaffold(
      appBar: AppBar(
        // 이름이나 별칭을 바꾸면 채널 목록이 갱신되므로 제목도 따라가게 한다.
        title: Consumer(
          builder: (context, ref, _) => Text(
            ref
                .watch(
                  channelDirectoryProvider(session).select((s) => s.channels),
                )
                .firstWhere((c) => c.id == channel.id, orElse: () => channel)
                .label,
          ),
        ),
      ),
      body: ListView(
        children: [
          ListTile(
            title: const Text('채널 알림'),
            subtitle: Text(state.muted ? '꺼짐' : '켜짐'),
            trailing: Icon(
              state.muted
                  ? Icons.notifications_off_outlined
                  : Icons.notifications_active_outlined,
            ),
            onTap: busy ? null : model.toggleMuted,
          ),
          ListTile(
            title: const Text('나만의 채널 별칭'),
            onTap: () async {
              final value = await promptText(
                context,
                '채널 별칭',
                initial: channel.label,
              );
              if (value != null && await model.setAlias(value)) {
                await chat.refreshChannels();
              }
            },
          ),
          ListTile(
            title: const Text('별칭 초기화'),
            onTap: () async {
              if (await model.clearAlias()) await chat.refreshChannels();
            },
          ),
          if (owner || (!channel.isPrivate && chat.canCreateChannels))
            ListTile(
              title: const Text('채널 이름 변경'),
              onTap: () async {
                final value = await promptText(
                  context,
                  '채널 이름',
                  initial: channel.name,
                );
                if (value != null && await model.rename(value)) {
                  await chat.refreshChannels();
                }
              },
            ),
          if (channel.isPrivate) ...[
            ListTile(
              title: const Text('멤버 초대'),
              leading: const Icon(Icons.person_add_outlined),
              onTap: busy ? null : invite,
            ),
            for (final m in state.members)
              ListTile(
                title: Text(m.label),
                subtitle: Text(m.isOwner ? '방장' : '멤버'),
                trailing: owner && m.username != me
                    ? PopupMenuButton<String>(
                        onSelected: (action) async {
                          if (!await confirmAction(
                            context,
                            action == 'owner' ? '방장을 위임할까요?' : '멤버를 내보낼까요?',
                          )) {
                            return;
                          }
                          await (action == 'owner'
                              ? model.transferOwner(m.username)
                              : model.removeMember(m.username));
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'owner', child: Text('방장 위임')),
                          PopupMenuItem(value: 'remove', child: Text('내보내기')),
                        ],
                      )
                    : null,
              ),
            ListTile(
              title: const Text('채널 나가기'),
              onTap: () async {
                if (!await confirmAction(context, '채널에서 나갈까요?')) return;
                if (!await model.leave()) return;
                chat.showChannelList();
                await chat.refreshChannels();
                if (context.mounted) Navigator.pop(context);
              },
            ),
          ],
          if (busy) const LinearProgressIndicator(),
        ],
      ),
    );
  }
}
