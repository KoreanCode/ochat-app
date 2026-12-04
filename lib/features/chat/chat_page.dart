import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/widgets/action_dialogs.dart';
import '../../core/widgets/attachment_view.dart';
import '../../core/models/ochat_models.dart';
import '../../core/design/ochat_design.dart';
import '../../core/session/ochat_session.dart';
import 'chat_controller.dart';
import 'widgets/chat_message_list.dart';
import 'widgets/chat_date_divider.dart';
import 'widgets/mention_input_controller.dart';
import 'widgets/message_bubble.dart';
export 'widgets/channel_drawer.dart';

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
                            child: MessageBubble(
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
                              session: widget.session,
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
                              session: widget.session,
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
