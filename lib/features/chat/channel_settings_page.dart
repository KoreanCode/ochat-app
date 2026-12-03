import 'package:flutter/material.dart';
import '../../core/models/ochat_models.dart';
import '../../core/widgets/action_dialogs.dart';
import 'chat_controller.dart';

class ChannelSettingsPage extends StatefulWidget {
  const ChannelSettingsPage({
    super.key,
    required this.chat,
    required this.channel,
  });
  final ChatController chat;
  final OchatChannel channel;
  @override
  State<ChannelSettingsPage> createState() => _ChannelSettingsPageState();
}

class _ChannelSettingsPageState extends State<ChannelSettingsPage> {
  List<dynamic> members = [];
  bool busy = false, muted = false;
  String get base => '/api/channels/${Uri.encodeComponent(widget.channel.id)}';
  bool get owner => members.any(
    (m) =>
        m['username'] == widget.chat.session.user?.username &&
        m['role'] == 'owner',
  );
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final s = widget.chat.session;
      if (widget.channel.isPrivate) {
        final data = await s.api.request(s.serverUrl!, '$base/members');
        members = data['members'] ?? [];
      }
      final data = await s.api.request(s.serverUrl!, '/api/notification-mutes');
      muted = (data['mutedChannelIds'] as List? ?? []).contains(
        widget.channel.id,
      );
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) showFailure(context, e);
    }
  }

  Future<void> call(
    String path,
    String method, [
    Map<String, dynamic>? body,
  ]) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final s = widget.chat.session;
      await s.api.request(s.serverUrl!, path, method: method, body: body);
      await load();
    } catch (e) {
      if (mounted) showFailure(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> invite() async {
    try {
      final s = widget.chat.session;
      final users = await s.api.users(s.serverUrl!);
      if (!mounted) return;
      final name = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (context) => SafeArea(
          top: false,
          child: ListView(
            children: [
              for (final u in users.where(
                (u) =>
                    u.username != 'ai-assistant' &&
                    !members.any((m) => m['username'] == u.username),
              ))
                ListTile(
                  title: Text(u.displayName),
                  onTap: () => Navigator.pop(context, u.username),
                ),
            ],
          ),
        ),
      );
      if (name != null) {
        await call('$base/members', 'POST', {
          'usernames': [name],
        });
      }
    } catch (e) {
      if (mounted) showFailure(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.channel.label)),
    body: ListView(
      children: [
        ListTile(
          title: const Text('채널 알림'),
          subtitle: Text(muted ? '꺼짐' : '켜짐'),
          trailing: Icon(
            muted
                ? Icons.notifications_off_outlined
                : Icons.notifications_active_outlined,
          ),
          onTap: busy
              ? null
              : () => call(
                  '/api/notification-mutes/${Uri.encodeComponent(widget.channel.id)}',
                  muted ? 'DELETE' : 'PUT',
                  muted ? null : {'muted': true},
                ),
        ),
        ListTile(
          title: const Text('나만의 채널 별칭'),
          onTap: () async {
            final value = await promptText(
              context,
              '채널 별칭',
              initial: widget.channel.label,
            );
            if (value != null) {
              await call('$base/alias', 'PUT', {'alias': value});
              await widget.chat.refreshChannels();
            }
          },
        ),
        ListTile(
          title: const Text('별칭 초기화'),
          onTap: () async {
            await call('$base/alias', 'DELETE');
            await widget.chat.refreshChannels();
          },
        ),
        if (owner ||
            (!widget.channel.isPrivate && widget.chat.canCreateChannels))
          ListTile(
            title: const Text('채널 이름 변경'),
            onTap: () async {
              final value = await promptText(
                context,
                '채널 이름',
                initial: widget.channel.name,
              );
              if (value != null) {
                await call('$base/rename', 'PUT', {'name': value});
                await widget.chat.refreshChannels();
              }
            },
          ),
        if (widget.channel.isPrivate) ...[
          ListTile(
            title: const Text('멤버 초대'),
            leading: const Icon(Icons.person_add_outlined),
            onTap: busy ? null : invite,
          ),
          for (final m in members)
            ListTile(
              title: Text((m['displayName'] ?? m['username']).toString()),
              subtitle: Text(m['role'] == 'owner' ? '방장' : '멤버'),
              trailing:
                  owner && m['username'] != widget.chat.session.user?.username
                  ? PopupMenuButton<String>(
                      onSelected: (action) async {
                        if (!await confirmAction(
                          context,
                          action == 'owner' ? '방장을 위임할까요?' : '멤버를 내보낼까요?',
                        )) {
                          return;
                        }
                        await call(
                          action == 'owner'
                              ? '$base/owner'
                              : '$base/members/${Uri.encodeComponent(m['username'].toString())}',
                          action == 'owner' ? 'PUT' : 'DELETE',
                          action == 'owner'
                              ? {'username': m['username']}
                              : null,
                        );
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(
                          value: 'owner',
                          child: Text('방장 위임'),
                        ),
                        const PopupMenuItem(
                          value: 'remove',
                          child: Text('내보내기'),
                        ),
                      ],
                    )
                  : null,
            ),
          ListTile(
            title: const Text('채널 나가기'),
            onTap: () async {
              if (!await confirmAction(context, '채널에서 나갈까요?')) return;
              final s = widget.chat.session;
              try {
                await s.api.request(
                  s.serverUrl!,
                  '$base/members/${Uri.encodeComponent(s.user!.username)}',
                  method: 'DELETE',
                );
                widget.chat.showChannelList();
                await widget.chat.refreshChannels();
                if (context.mounted) Navigator.pop(context);
              } catch (e) {
                if (context.mounted) showFailure(context, e);
              }
            },
          ),
        ],
        if (busy) const LinearProgressIndicator(),
      ],
    ),
  );
}
