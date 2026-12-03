import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/widgets/action_dialogs.dart';
import '../../core/widgets/attachment_view.dart';
import '../../core/models/ochat_models.dart';
import '../../core/design/ochat_design.dart';
import '../../core/session/ochat_session.dart';
import '../../core/widgets/profile_avatar.dart';
import 'chat_controller.dart';
import 'widgets/chat_message_list.dart';
import 'widgets/chat_date_divider.dart';
import 'widgets/mention_text.dart';
import 'widgets/mention_input_controller.dart';

class ChatPage extends StatefulWidget {
  const ChatPage({super.key, required this.controller, required this.session});
  final ChatController controller;
  final OchatSession session;
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _input = MentionInputController();
  late final _mentionDeletion = MentionDeletionFormatter(
    () => _input.usernames,
  );
  RegExpMatch? get _mention {
    final cursor = _input.selection.baseOffset;
    if (cursor < 0 || cursor > _input.text.length) return null;
    return RegExp(
      r'(?:^|\s)@([^\s@]*)$',
    ).firstMatch(_input.text.substring(0, cursor));
  }

  void _insertMention(OchatUser user) {
    final match = _mention;
    if (match == null) return;
    final cursor = _input.selection.baseOffset;
    final start = _input.text.lastIndexOf('@', cursor - 1);
    final insertion = '@${user.username} ';
    _input.value = TextEditingValue(
      text: _input.text.replaceRange(start, cursor, insertion),
      selection: TextSelection.collapsed(offset: start + insertion.length),
    );
  }

  @override
  void initState() {
    super.initState();
    _input.addListener(_inputChanged);
  }

  void _inputChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.controller.setViewportAtLatest(false);
    _input.dispose();
    super.dispose();
  }

  void _send() {
    if (widget.controller.send(_input.text)) _input.clear();
  }

  Future<void> _messageActions(OchatMessage message) async {
    if (message.isPending || message.isDeleted) {
      return;
    }
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (message.sendFailed)
              ListTile(
                leading: const Icon(Icons.refresh),
                title: const Text('메시지 재전송'),
                onTap: () => Navigator.pop(context, 'retry'),
              ),
            ListTile(
              title: const Text('답장'),
              onTap: () => Navigator.pop(context, 'reply'),
            ),
            ListTile(
              title: const Text('복사'),
              onTap: () => Navigator.pop(context, 'copy'),
            ),
            if (message.authorUsername == widget.session.user?.username)
              ListTile(
                title: Text('메시지 수정'),
                onTap: () => Navigator.pop(context, 'edit'),
              ),
            if (message.authorUsername == widget.session.user?.username ||
                widget.controller.canCreateChannels)
              ListTile(
                title: Text('메시지 삭제'),
                onTap: () => Navigator.pop(context, 'delete'),
              ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    try {
      if (action == 'retry') {
        if (!widget.controller.retryMessage(message)) {
          showFailure(context, '서버 연결 후 다시 시도해주세요.');
        }
        return;
      }
      if (action == 'reply') widget.controller.replyTo(message);
      if (action == 'copy') {
        await Clipboard.setData(ClipboardData(text: message.content));
        return;
      }
      if (action == 'edit') {
        final text = await promptText(
          context,
          '메시지 수정',
          initial: message.content,
          multiline: true,
        );
        if (text != null) await widget.controller.editMessage(message, text);
      }
      if (mounted &&
          action == 'delete' &&
          await confirmAction(context, '메시지를 삭제할까요?')) {
        await widget.controller.deleteMessage(message);
      }
    } catch (e) {
      if (mounted) showFailure(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.controller,
    builder: (context, _) {
      final controller = widget.controller;
      _input.usernames = controller.mentionUsers
          .map((user) => user.username)
          .toSet();
      final channel = controller.selectedChannel;
      return Column(
        children: [
          Expanded(
            child:
                controller.preparingEntry ||
                    (controller.loadingMessages && controller.messages.isEmpty)
                ? Center(child: CircularProgressIndicator())
                : controller.messages.isEmpty
                ? const _EmptyChat()
                : ChatMessageList(
                    key: ValueKey('${channel?.id}:${controller.entryRevision}'),
                    messageIds: controller.messages.map((m) => m.id).toList(),
                    unreadMessageId:
                        controller.entryTargetMessageId ??
                        controller.entryUnreadMessageId,
                    followLatest: controller.messages.last.isPending,
                    hasOlder: controller.hasOlder,
                    loadingOlder: controller.loadingOlder,
                    onLoadOlder: controller.loadOlder,
                    onAtLatestChanged: (value) =>
                        controller.setViewportAtLatest(
                          value &&
                              (ModalRoute.of(context)?.isCurrent ?? false) &&
                              !Scaffold.of(context).isDrawerOpen,
                        ),
                    itemBuilder: (context, index) {
                      final message = controller.messages[index];
                      final previous = index > 0
                          ? controller.messages[index - 1]
                          : null;
                      final next = index + 1 < controller.messages.length
                          ? controller.messages[index + 1]
                          : null;
                      final showTimestamp =
                          next == null ||
                          next.authorUsername != message.authorUsername ||
                          !_isSameMinute(message.createdAt, next.createdAt);
                      final showIdentity =
                          previous == null ||
                          previous.authorUsername != message.authorUsername ||
                          !_isSameMinute(previous.createdAt, message.createdAt);
                      final showDate = startsNewChatDay(
                        message.createdAt,
                        previous?.createdAt,
                      );
                      var swipeOffset = 0.0;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (showDate)
                            ChatDateDivider(date: message.createdAt),
                          GestureDetector(
                            onHorizontalDragStart: (_) => swipeOffset = 0,
                            onHorizontalDragUpdate: (details) =>
                                swipeOffset += details.delta.dx,
                            onHorizontalDragEnd: (_) {
                              if (swipeOffset < -64 &&
                                  !message.isDeleted &&
                                  !message.isPending) {
                                controller.replyTo(message);
                              }
                            },
                            onLongPress: () => _messageActions(message),
                            child: _MessageBubble(
                              mentionUsers: controller.mentionUsers,
                              onRetry: () => controller.retryMessage(message),
                              reply: controller.messages
                                  .where((m) => m.id == message.parentMessageId)
                                  .firstOrNull,
                              onOpenReply: message.parentMessageId == null
                                  ? null
                                  : () async {
                                      try {
                                        await controller.openMessageContext(
                                          OchatMessage(
                                            id: message.parentMessageId!,
                                            channelId: message.channelId,
                                            authorUsername: '',
                                            authorDisplayName: '',
                                            content: '',
                                            createdAt: message.createdAt,
                                          ),
                                        );
                                      } catch (e) {
                                        if (context.mounted) {
                                          showFailure(context, e);
                                        }
                                      }
                                    },
                              message: message,
                              isMine:
                                  message.authorUsername ==
                                  widget.session.user?.username,
                              currentUser: widget.session.user,
                              compact: widget.session.compact,
                              showTimestamp: showTimestamp,
                              showIdentity: showIdentity,
                              serverUrl: widget.session.serverUrl,
                              sessionCookie: widget.session.api.cookie,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
          ),
          if (controller.error != null)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                controller.error!,
                style: TextStyle(color: context.colors.danger),
              ),
            ),
          if (controller.replyingTo != null)
            ListTile(
              dense: true,
              leading: const Icon(Icons.reply, size: 18),
              title: Text('${controller.replyingTo!.authorDisplayName}에게 답장'),
              subtitle: Text(
                controller.replyingTo!.content,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: IconButton(
                tooltip: '답장 취소',
                onPressed: () => controller.replyTo(null),
                icon: const Icon(Icons.close),
              ),
            ),
          if (controller.aiBusy)
            Padding(
              padding: EdgeInsets.all(8),
              child: Text('AI 비서가 응답하고 있습니다…', style: OchatText.caption),
            ),
          if (_mention != null)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: OchatSpace.x3),
              clipBehavior: Clip.antiAlias,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.all(OchatRadius.control),
              ),
              constraints: const BoxConstraints(maxHeight: 160),
              child: ListView(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                children: [
                  for (final user
                      in controller.mentionUsers
                          .where(
                            (u) => '${u.username} ${u.displayName}'
                                .toLowerCase()
                                .contains(_mention!.group(1)!.toLowerCase()),
                          )
                          .take(5))
                    Semantics(
                      button: true,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _insertMention(user),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 32),
                          alignment: Alignment.centerLeft,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 6,
                          ),
                          child: Text(
                            user.displayName,
                            style: const TextStyle(
                              color: OchatColor.onPrimary,
                              fontSize: 14,
                              height: 1.3,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          if (controller.uploadingAttachments) const LinearProgressIndicator(),
          if (controller.draftAttachments.isNotEmpty)
            SizedBox(
              height: 52,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (final file in controller.draftAttachments)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: InputChip(
                        avatar: const Icon(Icons.attach_file, size: 16),
                        label: Text(file.filename),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => AttachmentView(
                              attachment: file,
                              serverUrl: widget.session.serverUrl!,
                              cookie: widget.session.api.cookie,
                            ),
                          ),
                        ),
                        onDeleted: () => controller.removeDraftAttachment(file),
                      ),
                    ),
                ],
              ),
            ),
          SafeArea(
            key: const ValueKey('chat-composer'),
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(12, 4, 12, 16),
              child: Container(
                constraints: BoxConstraints(minHeight: 46),
                padding: EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  color: context.colors.input,
                  border: Border.all(color: context.colors.border),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    IconButton(
                      onPressed: channel == null
                          ? null
                          : controller.attachFiles,
                      tooltip: '파일 첨부',
                      icon: Icon(Icons.add, size: 20),
                      constraints: BoxConstraints.tightFor(
                        width: 36,
                        height: 44,
                      ),
                      padding: EdgeInsets.zero,
                    ),
                    Expanded(
                      child: TextField(
                        controller: _input,
                        inputFormatters: [_mentionDeletion],
                        minLines: 1,
                        maxLines: 5,
                        keyboardType: TextInputType.multiline,
                        textInputAction: TextInputAction.newline,
                        textAlignVertical: TextAlignVertical.center,
                        style: TextStyle(fontSize: 14, height: 1.5),
                        decoration: InputDecoration(
                          hintText: '메시지를 입력하세요',
                          isDense: true,
                          filled: false,
                          contentPadding: EdgeInsets.symmetric(vertical: 12),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                        ),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: 6),
                      child: SizedBox.square(
                        dimension: 32,
                        child: IconButton.filled(
                          onPressed:
                              channel == null || controller.uploadingAttachments
                              ? null
                              : _send,
                          tooltip: '메시지 보내기',
                          padding: EdgeInsets.zero,
                          iconSize: 18,
                          icon: Icon(Icons.arrow_upward),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}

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
                              onReorder: (a, b) async {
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

class _EmptyChat extends StatelessWidget {
  const _EmptyChat();
  @override
  Widget build(BuildContext context) => Center(
    child: Text(
      '아직 메시지가 없습니다.\n첫 메시지를 남겨보세요.',
      textAlign: TextAlign.center,
      style: TextStyle(color: context.colors.tertiaryText),
    ),
  );
}

bool _isSameMinute(DateTime first, DateTime second) =>
    first.year == second.year &&
    first.month == second.month &&
    first.day == second.day &&
    first.hour == second.hour &&
    first.minute == second.minute;

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.isMine,
    this.currentUser,
    required this.showTimestamp,
    required this.showIdentity,
    this.compact = false,
    this.serverUrl,
    this.sessionCookie,
    this.reply,
    this.onOpenReply,
    this.mentionUsers = const [],
    this.onRetry,
  });
  final OchatMessage? reply;
  final VoidCallback? onOpenReply;
  final List<OchatUser> mentionUsers;
  final VoidCallback? onRetry;
  final OchatMessage message;
  final bool isMine;
  final OchatUser? currentUser;
  final bool showTimestamp;
  final bool showIdentity;
  final bool compact;
  final String? serverUrl;
  final String? sessionCookie;
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(
      bottom: showTimestamp ? (compact ? 8 : 14) : OchatSpace.x1,
    ),
    child: Row(
      mainAxisAlignment: isMine
          ? MainAxisAlignment.end
          : MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!isMine && showIdentity)
          ProfileAvatar(
            name: message.authorDisplayName,
            imageUrl: message.authorAvatar,
            serverUrl: serverUrl,
            sessionCookie: sessionCookie,
            backgroundColor: context.colors.subtle,
          ),
        if (!isMine && !showIdentity) SizedBox(width: 38),
        if (!isMine) SizedBox(width: 9),
        Flexible(
          child: Column(
            crossAxisAlignment: isMine
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: [
              if (showIdentity) ...[
                Text(
                  isMine ? '나' : message.authorDisplayName,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: context.colors.primaryText,
                  ),
                ),
                SizedBox(height: 4),
              ],
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (isMine && _hasMetadata) _metadata(context),
                  Flexible(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: isMine
                          ? CrossAxisAlignment.end
                          : CrossAxisAlignment.start,
                      children: [
                        Container(
                          constraints: BoxConstraints(maxWidth: 270),
                          padding: const EdgeInsets.symmetric(
                            horizontal: OchatSpace.x3,
                            vertical: OchatSpace.x2,
                          ),
                          decoration: BoxDecoration(
                            color: isMine
                                ? context.colors.ownMessage
                                : context.colors.subtle,
                            borderRadius: BorderRadius.all(OchatRadius.surface),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (!message.isDeleted &&
                                  message.parentMessageId != null)
                                InkWell(
                                  onTap: onOpenReply,
                                  child: Padding(
                                    padding: const EdgeInsets.only(
                                      bottom: OchatSpace.x2,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          reply?.authorDisplayName ?? '원본 메시지',
                                          style: OchatText.caption,
                                        ),
                                        Text(
                                          reply?.isDeleted == true
                                              ? '삭제된 메시지입니다.'
                                              : reply?.content ?? '원본 보기',
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: context.colors.secondaryText,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ExpandableMentionText(
                                text: message.isDeleted
                                    ? '삭제된 메시지입니다.'
                                    : message.content,
                                users: mentionUsers,
                              ),
                            ],
                          ),
                        ),
                        if (!message.isDeleted &&
                            message.attachments.isNotEmpty) ...[
                          SizedBox(height: OchatSpace.x1),
                          for (final attachment in message.attachments)
                            InkWell(
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) => AttachmentView(
                                    attachment: attachment,
                                    serverUrl: serverUrl!,
                                    cookie: sessionCookie,
                                  ),
                                ),
                              ),
                              child: Container(
                                margin: EdgeInsets.only(top: OchatSpace.x1),
                                padding: EdgeInsets.all(OchatSpace.x2),
                                decoration: BoxDecoration(
                                  color: context.colors.surfaceRaised,
                                  borderRadius: BorderRadius.all(
                                    OchatRadius.control,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.insert_drive_file_outlined,
                                      size: 16,
                                      color: context.colors.secondaryText,
                                    ),
                                    SizedBox(width: OchatSpace.x1),
                                    Flexible(
                                      child: Text(
                                        attachment.filename,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: context.colors.primaryText,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                  if (!isMine && _hasMetadata) _metadata(context),
                ],
              ),
              if (message.sendFailed)
                TextButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('재전송'),
                ),
            ],
          ),
        ),
        if (isMine) SizedBox(width: 8),
        if (isMine && !showIdentity) SizedBox(width: 38),
        if (isMine && showIdentity)
          ProfileAvatar(
            name: currentUser?.displayName ?? message.authorDisplayName,
            imageUrl: currentUser?.avatar ?? message.authorAvatar,
            serverUrl: serverUrl,
            sessionCookie: sessionCookie,
            backgroundColor: context.colors.ownMessage,
          ),
      ],
    ),
  );

  bool get _hasMetadata =>
      showTimestamp ||
      (message.unreadCount != null && message.unreadCount! > 0);

  Widget _metadata(BuildContext context) => Padding(
    padding: EdgeInsets.only(
      left: isMine ? 0 : 4,
      right: isMine ? 4 : 0,
      bottom: 2,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: isMine
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        if (message.unreadCount != null && message.unreadCount! > 0)
          Text(
            '${message.unreadCount}',
            style: TextStyle(fontSize: 10, color: context.colors.accent),
          ),
        if (showTimestamp)
          Text(
            '${message.createdAt.hour.toString().padLeft(2, '0')}:${message.createdAt.minute.toString().padLeft(2, '0')}${message.isPending
                ? ' 전송 중'
                : message.sendFailed
                ? ' 전송 실패'
                : ''}',
            style: TextStyle(fontSize: 10, color: context.colors.tertiaryText),
          ),
      ],
    ),
  );
}
