import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/ochat_ui.dart';
import '../../../core/session/ochat_session.dart';
import '../presentation/channel_directory_view_model.dart';
import '../presentation/chat_view_model.dart';

class ChannelDrawer extends ConsumerStatefulWidget {
  const ChannelDrawer({
    super.key,
    required this.session,
    required this.onClose,
    required this.onOpenSettings,
    required this.onOpenFiles,
    this.asPage = false,
  });
  final OchatSession session;
  final VoidCallback onClose;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenFiles;
  final bool asPage;
  @override
  ConsumerState<ChannelDrawer> createState() => _ChannelDrawerState();
}

class _ChannelDrawerState extends ConsumerState<ChannelDrawer> {
  bool _channelsOpen = true;
  bool _dmsOpen = true;
  ChatViewModel get _chat =>
      ref.read(chatViewModelProvider(widget.session).notifier);

  @override
  Widget build(BuildContext context) {
    final directory = ref.watch(channelDirectoryProvider(widget.session));
    final (selectedId, loadingChannels) = ref.watch(
      chatViewModelProvider(
        widget.session,
      ).select((s) => (s.selectedChannel?.id, s.loadingChannels)),
    );
    final content = SafeArea(
      child: Column(
        children: [
          if (!widget.asPage)
            ListTile(
              leading: SizedBox(
                width: 34,
                height: 34,
                child: Image.asset(
                  'assets/images/ochat-logo.png',
                  fit: BoxFit.contain,
                ),
              ),
              title: Text(
                "O'chat",
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          if (!widget.asPage) Divider(),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Transform.translate(
                  offset: Offset(-OchatSpace.x1, 0),
                  child: IconButton(
                    icon: Icon(
                      _channelsOpen ? Icons.expand_more : Icons.chevron_right,
                    ),
                    tooltip: _channelsOpen ? '채널 목록 접기' : '채널 목록 펼치기',
                    iconSize: 16,
                    color: context.colors.tertiaryText,
                    padding: EdgeInsets.zero,
                    constraints: BoxConstraints.tightFor(width: 40, height: 40),
                    onPressed: () =>
                        setState(() => _channelsOpen = !_channelsOpen),
                  ),
                ),
                Expanded(
                  child: Transform.translate(
                    offset: Offset(-OchatSpace.x2, 0),
                    child: Text(
                      '채널',
                      style: TextStyle(color: context.colors.secondaryText),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '채널 순서 변경',
                  icon: Icon(Icons.swap_vert),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (context) => Scaffold(
                        appBar: AppBar(title: Text('채널 순서')),
                        body: Consumer(
                          builder: (context, ref, _) => ReorderableListView(
                            onReorderItem: (a, b) async {
                              try {
                                await ref
                                    .read(
                                      channelDirectoryProvider(
                                        widget.session,
                                      ).notifier,
                                    )
                                    .reorder(a, b);
                              } catch (e) {
                                if (context.mounted) showFailure(context, e);
                              }
                            },
                            children: [
                              for (final c in ref.watch(
                                channelDirectoryProvider(
                                  widget.session,
                                ).select((s) => s.channels),
                              ))
                                ListTile(
                                  key: ValueKey(c.id),
                                  title: Text(c.label),
                                  trailing: Icon(Icons.drag_handle),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: context.colors.surfaceRaised,
                    builder: (context) => SafeArea(
                      top: false,
                      child: _CreateChannelSheet(
                        session: widget.session,
                        onCreated: widget.onClose,
                      ),
                    ),
                  ),
                  icon: Icon(Icons.add),
                  tooltip: '채널 추가',
                  iconSize: 20,
                  color: context.colors.secondaryText,
                  padding: EdgeInsets.zero,
                  constraints: BoxConstraints.tightFor(width: 40, height: 40),
                ),
              ],
            ),
          ),
          Expanded(
            child: loadingChannels
                ? const OchatLoading()
                : ListView(
                    children: [
                      if (_channelsOpen)
                        for (final channel in directory.channels)
                          ListTile(
                            minTileHeight: 46,
                            visualDensity: VisualDensity(vertical: -3),
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: OchatSpace.x4,
                            ),
                            minLeadingWidth: 40,
                            horizontalTitleGap: 0,
                            leading: SizedBox(
                              width: 40,
                              child: Align(
                                alignment: Alignment.center,
                                child: Icon(Icons.tag, size: 18),
                              ),
                            ),
                            title: Text(channel.label),
                            trailing:
                                (directory.unreadCounts[channel.id] ?? 0) > 0
                                ? OchatCountBadge(
                                    count: directory.unreadCounts[channel.id]!,
                                  )
                                : null,
                            selected: channel.id == selectedId,
                            onTap: () async {
                              final chat = _chat;
                              widget.onClose();
                              await chat.selectChannel(channel);
                            },
                          ),
                      Divider(),
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: OchatSpace.x4,
                        ),
                        child: Row(
                          children: [
                            Transform.translate(
                              offset: Offset(-OchatSpace.x1, 0),
                              child: IconButton(
                                icon: Icon(
                                  _dmsOpen
                                      ? Icons.expand_more
                                      : Icons.chevron_right,
                                ),
                                tooltip: _dmsOpen ? 'DM 목록 접기' : 'DM 목록 펼치기',
                                iconSize: 16,
                                color: context.colors.tertiaryText,
                                padding: EdgeInsets.zero,
                                constraints: BoxConstraints.tightFor(
                                  width: 40,
                                  height: 40,
                                ),
                                onPressed: () =>
                                    setState(() => _dmsOpen = !_dmsOpen),
                              ),
                            ),
                            Expanded(
                              child: Transform.translate(
                                offset: Offset(-OchatSpace.x2, 0),
                                child: Text(
                                  '다이렉트 메시지',
                                  style: TextStyle(
                                    color: context.colors.secondaryText,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_dmsOpen) ...[
                        if (directory.directChannels.isEmpty)
                          Padding(
                            padding: EdgeInsets.all(OchatSpace.x4),
                            child: Text(
                              '대화가 없습니다.',
                              style: TextStyle(
                                color: context.colors.tertiaryText,
                              ),
                            ),
                          ),
                        for (final channel in directory.directChannels)
                          ListTile(
                            minTileHeight: 46,
                            visualDensity: VisualDensity(vertical: -3),
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: OchatSpace.x4,
                            ),
                            minLeadingWidth: 40,
                            horizontalTitleGap: 0,
                            leading: SizedBox(
                              width: 40,
                              child: Align(
                                alignment: Alignment.center,
                                child: Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color:
                                        directory.onlineUsernames.contains(
                                          channel.otherUsername,
                                        )
                                        ? context.colors.success
                                        : context.colors.tertiaryText,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                            ),
                            title: Text(channel.otherDisplayName),
                            selected: channel.id == selectedId,
                            onTap: () async {
                              final chat = _chat;
                              widget.onClose();
                              await chat.selectDirectChannel(channel);
                            },
                          ),
                      ],
                      Divider(),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          OchatSpace.x4,
                          OchatSpace.x3,
                          OchatSpace.x4,
                          OchatSpace.x1,
                        ),
                        child: Text(
                          '메뉴',
                          style: TextStyle(color: context.colors.tertiaryText),
                        ),
                      ),
                      ListTile(
                        minTileHeight: 44,
                        visualDensity: VisualDensity(vertical: -3),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: OchatSpace.x4,
                        ),
                        minLeadingWidth: 40,
                        horizontalTitleGap: 0,
                        leading: SizedBox(
                          width: 40,
                          child: Align(
                            alignment: Alignment.center,
                            child: Icon(
                              Icons.folder_outlined,
                              size: 18,
                              color: context.colors.secondaryText,
                            ),
                          ),
                        ),
                        title: Text('파일함'),
                        onTap: () {
                          widget.onClose();
                          widget.onOpenFiles();
                        },
                      ),
                      ListTile(
                        minTileHeight: 44,
                        visualDensity: VisualDensity(vertical: -3),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: OchatSpace.x4,
                        ),
                        minLeadingWidth: 40,
                        horizontalTitleGap: 0,
                        leading: SizedBox(
                          width: 40,
                          child: Align(
                            alignment: Alignment.center,
                            child: Icon(
                              Icons.settings_outlined,
                              size: 18,
                              color: context.colors.secondaryText,
                            ),
                          ),
                        ),
                        title: Text('설정'),
                        onTap: () {
                          widget.onClose();
                          widget.onOpenSettings();
                        },
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
    return widget.asPage ? content : Drawer(child: content);
  }
}

class _CreateChannelSheet extends ConsumerStatefulWidget {
  const _CreateChannelSheet({required this.session, required this.onCreated});
  final OchatSession session;
  final VoidCallback onCreated;
  @override
  ConsumerState<_CreateChannelSheet> createState() =>
      _CreateChannelSheetState();
}

class _CreateChannelSheetState extends ConsumerState<_CreateChannelSheet> {
  ChatViewModel get _chat =>
      ref.read(chatViewModelProvider(widget.session).notifier);

  final _name = TextEditingController();
  bool _creating = false;
  bool _private = true;
  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_name.text.trim().isEmpty || _creating) return;
    setState(() => _creating = true);
    final created = await _chat.createChannel(_name.text, isPrivate: _private);
    if (!mounted) return;
    if (!created) {
      setState(() => _creating = false);
      return;
    }
    Navigator.pop(context);
    widget.onCreated();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(
      left: OchatSpace.x4,
      right: OchatSpace.x4,
      top: OchatSpace.x2,
      bottom: MediaQuery.viewInsetsOf(context).bottom + OchatSpace.x4,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const OchatSheetHandle(),
        SizedBox(height: OchatSpace.x4),
        Text('채널 추가', style: OchatText.heading2),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('비공개 채널'),
          subtitle: Text('초대받은 멤버만 참여할 수 있습니다.'),
          value: _private,
          onChanged: _chat.canCreateChannels
              ? (v) => setState(() => _private = v ?? true)
              : null,
        ),
        SizedBox(height: OchatSpace.x3),
        TextField(
          controller: _name,
          autofocus: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _create(),
          decoration: InputDecoration(labelText: '채널명', hintText: '예: 프로젝트-공지'),
        ),
        SizedBox(height: OchatSpace.x3),
        FilledButton(
          onPressed: _creating ? null : _create,
          child: _creating ? const OchatButtonSpinner() : Text('채널 만들기'),
        ),
      ],
    ),
  );
}
