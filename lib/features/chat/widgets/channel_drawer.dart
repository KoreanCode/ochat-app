import 'package:flutter/material.dart';
import '../../../core/widgets/action_dialogs.dart';
import '../../../core/design/ochat_design.dart';
import '../chat_controller.dart';

class ChannelDrawer extends StatefulWidget {
  const ChannelDrawer({
    super.key,
    required this.controller,
    required this.onClose,
    required this.onOpenSettings,
    required this.onOpenFiles,
    this.asPage = false,
  });
  final ChatController controller;
  final VoidCallback onClose;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenFiles;
  final bool asPage;
  @override
  State<ChannelDrawer> createState() => _ChannelDrawerState();
}

class _ChannelDrawerState extends State<ChannelDrawer> {
  bool _channelsOpen = true;
  bool _dmsOpen = true;
  @override
  Widget build(BuildContext context) {
    final content = AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) => SafeArea(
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
                      constraints: BoxConstraints.tightFor(
                        width: 40,
                        height: 40,
                      ),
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
                          body: AnimatedBuilder(
                            animation: widget.controller,
                            builder: (context, _) => ReorderableListView(
                              onReorderItem: (a, b) async {
                                try {
                                  await widget.controller.reorderChannels(a, b);
                                } catch (e) {
                                  if (context.mounted) showFailure(context, e);
                                }
                              },
                              children: [
                                for (final c in widget.controller.channels)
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
                          controller: widget.controller,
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
              child: widget.controller.loadingChannels
                  ? Center(child: CircularProgressIndicator())
                  : ListView(
                      children: [
                        if (_channelsOpen)
                          for (final channel in widget.controller.channels)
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
                                  (widget.controller.unreadChannelCounts[channel
                                              .id] ??
                                          0) >
                                      0
                                  ? _UnreadBadge(
                                      count: widget
                                          .controller
                                          .unreadChannelCounts[channel.id]!,
                                    )
                                  : null,
                              selected:
                                  channel.id ==
                                  widget.controller.selectedChannel?.id,
                              onTap: () async {
                                widget.onClose();
                                await widget.controller.selectChannel(channel);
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
                          if (widget.controller.directChannels.isEmpty)
                            Padding(
                              padding: EdgeInsets.all(OchatSpace.x4),
                              child: Text(
                                '대화가 없습니다.',
                                style: TextStyle(
                                  color: context.colors.tertiaryText,
                                ),
                              ),
                            ),
                          for (final channel
                              in widget.controller.directChannels)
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
                                          widget.controller.onlineUsernames
                                              .contains(channel.otherUsername)
                                          ? context.colors.success
                                          : context.colors.tertiaryText,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                              ),
                              title: Text(channel.otherDisplayName),
                              selected:
                                  channel.id ==
                                  widget.controller.selectedChannel?.id,
                              onTap: () async {
                                widget.onClose();
                                await widget.controller.selectDirectChannel(
                                  channel,
                                );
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
                            style: TextStyle(
                              color: context.colors.tertiaryText,
                            ),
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
      ),
    );
    return widget.asPage ? content : Drawer(child: content);
  }
}

class _UnreadBadge extends StatelessWidget {
  const _UnreadBadge({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) => Container(
    constraints: BoxConstraints(minWidth: 20),
    padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: Color.fromARGB(255, 245, 46, 46),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      count > 99 ? '99+' : '$count',
      textAlign: TextAlign.center,
      style: TextStyle(
        color: Colors.white,
        fontSize: 11,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _CreateChannelSheet extends StatefulWidget {
  const _CreateChannelSheet({
    required this.controller,
    required this.onCreated,
  });
  final ChatController controller;
  final VoidCallback onCreated;
  @override
  State<_CreateChannelSheet> createState() => _CreateChannelSheetState();
}

class _CreateChannelSheetState extends State<_CreateChannelSheet> {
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
    final created = await widget.controller.createChannel(
      _name.text,
      isPrivate: _private,
    );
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
        Center(child: SizedBox(width: 36, child: Divider(thickness: 3))),
        SizedBox(height: OchatSpace.x4),
        Text('채널 추가', style: OchatText.heading2),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('비공개 채널'),
          subtitle: Text('초대받은 멤버만 참여할 수 있습니다.'),
          value: _private,
          onChanged: widget.controller.canCreateChannels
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
          child: _creating
              ? SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text('채널 만들기'),
        ),
      ],
    ),
  );
}
