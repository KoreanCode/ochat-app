import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../../core/design/ochat_design.dart';
import '../../../core/models/ochat_models.dart';
import '../../../core/session/ochat_session.dart';
import '../../../core/widgets/attachment_view.dart';
import '../domain/message_merge.dart';

/// 말풍선 아래에 붙는 첨부 하나. 이미지는 미리보기로, 나머지는 파일 이름으로
/// 보여 주고, 누르면 첨부 보기 화면을 연다.
class MessageAttachmentTile extends StatefulWidget {
  const MessageAttachmentTile({
    super.key,
    required this.attachment,
    required this.session,
  });
  final OchatAttachment attachment;
  final OchatSession session;

  /// 미리보기 한 변의 최대 길이.
  static const previewSize = 200.0;

  @override
  State<MessageAttachmentTile> createState() => _MessageAttachmentTileState();
}

class _MessageAttachmentTileState extends State<MessageAttachmentTile> {
  // 스크롤로 위젯이 다시 만들어져도 같은 이미지를 또 받지 않는다. 오래된 것부터 버린다.
  static final _cache = <String, Uint8List>{};
  static const _cacheLimit = 40;
  Future<Uint8List?>? _preview;

  bool get _isImage {
    final attachment = widget.attachment;
    final mimeType = attachment.mimeType.isNotEmpty
        ? attachment.mimeType
        : attachmentMimeType(attachment.filename.split('.').last);
    return mimeType.startsWith('image/');
  }

  @override
  void initState() {
    super.initState();
    if (_isImage) _preview = _load();
  }

  @override
  void didUpdateWidget(covariant MessageAttachmentTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.attachment.url != widget.attachment.url) {
      _preview = _isImage ? _load() : null;
    }
  }

  Future<Uint8List?> _load() async {
    final serverUrl = widget.session.serverUrl;
    final url = widget.attachment.url;
    if (serverUrl == null || url.isEmpty) return null;
    final key = '$serverUrl|$url';
    final cached = _cache[key];
    if (cached != null) return cached;
    try {
      final bytes = Uint8List.fromList(
        await widget.session.api.download(
          serverUrl,
          url.startsWith('http://') || url.startsWith('https://')
              ? url
              : '/${url.replaceFirst(RegExp(r'^/+'), '')}',
        ),
      );
      _cache[key] = bytes;
      if (_cache.length > _cacheLimit) _cache.remove(_cache.keys.first);
      return bytes;
    } catch (_) {
      // 미리보기를 못 받으면 파일 이름으로 보여 준다.
      return null;
    }
  }

  void _open() => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => AttachmentView(
        attachment: widget.attachment,
        session: widget.session,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final preview = _preview;
    return Padding(
      padding: const EdgeInsets.only(top: OchatSpace.x1),
      child: InkWell(
        onTap: _open,
        borderRadius: const BorderRadius.all(OchatRadius.control),
        child: preview == null
            ? _fileChip(context)
            : FutureBuilder<Uint8List?>(
                future: preview,
                builder: (context, snapshot) {
                  final bytes = snapshot.data;
                  if (snapshot.connectionState != ConnectionState.done) {
                    return _placeholder(context);
                  }
                  if (bytes == null) return _fileChip(context);
                  return ClipRRect(
                    borderRadius: const BorderRadius.all(OchatRadius.control),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: MessageAttachmentTile.previewSize,
                        maxHeight: MessageAttachmentTile.previewSize,
                      ),
                      child: Image.memory(
                        bytes,
                        fit: BoxFit.cover,
                        // 원본 해상도로 디코딩하지 않아 메모리를 아낀다.
                        cacheWidth:
                            (MessageAttachmentTile.previewSize *
                                    MediaQuery.devicePixelRatioOf(context))
                                .round(),
                        semanticLabel: widget.attachment.filename,
                        errorBuilder: (context, _, _) => _fileChip(context),
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }

  Widget _placeholder(BuildContext context) => Container(
    width: 120,
    height: 90,
    decoration: BoxDecoration(
      color: context.colors.surfaceRaised,
      borderRadius: const BorderRadius.all(OchatRadius.control),
    ),
    alignment: Alignment.center,
    child: const SizedBox(
      width: 18,
      height: 18,
      child: CircularProgressIndicator(strokeWidth: 2),
    ),
  );

  Widget _fileChip(BuildContext context) => Container(
    padding: const EdgeInsets.all(OchatSpace.x2),
    decoration: BoxDecoration(
      color: context.colors.surfaceRaised,
      borderRadius: const BorderRadius.all(OchatRadius.control),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.insert_drive_file_outlined,
          size: 16,
          color: context.colors.secondaryText,
        ),
        const SizedBox(width: OchatSpace.x1),
        Flexible(
          child: Text(
            widget.attachment.filename,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: context.colors.primaryText),
          ),
        ),
      ],
    ),
  );
}
