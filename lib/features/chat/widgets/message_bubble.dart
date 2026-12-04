import 'package:flutter/material.dart';
import '../../../core/widgets/attachment_view.dart';
import '../../../core/models/ochat_models.dart';
import '../../../core/design/ochat_design.dart';
import '../../../core/session/ochat_session.dart';
import '../../../core/widgets/profile_avatar.dart';
import 'mention_text.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.isMine,
    this.currentUser,
    required this.showTimestamp,
    required this.showIdentity,
    this.compact = false,
    this.session,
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
  final OchatSession? session;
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
            session: session,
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
                                    session: session!,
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
            session: session,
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
