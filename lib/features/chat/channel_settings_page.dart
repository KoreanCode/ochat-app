import 'package:flutter/material.dart';
import '../../core/data/user_repository.dart';
import '../../core/models/ochat_models.dart';
import '../../core/session/session_api.dart';
import '../../core/widgets/action_dialogs.dart';
import 'chat_controller.dart';
import 'data/channel_repository.dart';
import 'domain/channel_models.dart';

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
  List<ChannelMember> members = [];
  bool busy = false, muted = false;
  late final _api = SessionApi(widget.chat.session);
  late final _channels = ChannelRepository(_api);
  String get _id => widget.channel.id;
  String? get _me => widget.chat.session.user?.username;
  bool get owner => members.any((m) => m.username == _me && m.isOwner);
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final loadedMembers = widget.channel.isPrivate
          ? await _channels.members(_id)
          : const <ChannelMember>[];
      final loadedMuted = await _channels.isMuted(_id);
      if (mounted) {
        setState(() {
          members = loadedMembers;
          muted = loadedMuted;
        });
      }
    } catch (e) {
      if (mounted) showFailure(context, e);
    }
  }

  /// 변경 요청을 보내고 화면을 다시 불러온다. 진행 중에는 중복 요청을 막는다.
  Future<void> call(Future<void> Function() action) async {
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
      final name = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (context) => SafeArea(
          top: false,
          child: ListView(
            children: [
              for (final u in users.where(
                (u) => !members.any((m) => m.username == u.username),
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
        await call(() => _channels.invite(_id, [name]));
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
              : () => call(() => _channels.setMuted(_id, !muted)),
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
              await call(() => _channels.setAlias(_id, value));
              await widget.chat.refreshChannels();
            }
          },
        ),
        ListTile(
          title: const Text('별칭 초기화'),
          onTap: () async {
            await call(() => _channels.clearAlias(_id));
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
                await call(() => _channels.rename(_id, value));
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
              title: Text(m.label),
              subtitle: Text(m.isOwner ? '방장' : '멤버'),
              trailing: owner && m.username != _me
                  ? PopupMenuButton<String>(
                      onSelected: (action) async {
                        if (!await confirmAction(
                          context,
                          action == 'owner' ? '방장을 위임할까요?' : '멤버를 내보낼까요?',
                        )) {
                          return;
                        }
                        await call(
                          () => action == 'owner'
                              ? _channels.transferOwner(_id, m.username)
                              : _channels.removeMember(_id, m.username),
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
              final me = _me;
              if (me == null) return;
              try {
                await _channels.removeMember(_id, me);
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
