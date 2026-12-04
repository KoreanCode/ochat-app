import 'package:flutter/material.dart';
import '../../../core/design/ochat_design.dart';
import '../../../core/models/ochat_models.dart';

class FileDetailsSheet extends StatelessWidget {
  const FileDetailsSheet({
    super.key,
    required this.file,
    required this.canDelete,
    required this.onClose,
    required this.onDownload,
    required this.onShare,
    this.onFavorite,
    this.onDelete,
  });

  final OchatDriveFile file;
  final bool canDelete;
  final VoidCallback onClose;
  final VoidCallback onDownload;
  final VoidCallback onShare;
  final VoidCallback? onFavorite;
  final VoidCallback? onDelete;

  String _size(int size) {
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(1)} KB';
    return '${(size / 1024 / 1024).toStringAsFixed(1)} MB';
  }

  String _date(DateTime? value) {
    if (value == null) return '-';
    return '${value.month.toString().padLeft(2, '0')}. ${value.day.toString().padLeft(2, '0')}.';
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: EdgeInsets.fromLTRB(20, 10, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(width: 36, child: Divider(thickness: 3)),
          SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 72,
                height: 72,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: context.colors.selected,
                  borderRadius: BorderRadius.all(OchatRadius.control),
                ),
                child: Icon(
                  file.mimeType?.startsWith('image/') == true
                      ? Icons.image_outlined
                      : Icons.description_outlined,
                  color: context.colors.primary,
                  size: 30,
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        file.filename,
                        style: OchatText.heading3,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      SizedBox(height: 5),
                      Text(
                        '${file.mimeType?.split('/').last.toUpperCase() ?? '파일'} · ${_size(file.size)}',
                        style: TextStyle(color: context.colors.tertiaryText),
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(onPressed: onClose, icon: Icon(Icons.close)),
            ],
          ),
          SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(14),
            decoration: BoxDecoration(
              border: Border.all(color: context.colors.border),
              borderRadius: BorderRadius.all(OchatRadius.control),
            ),
            child: Wrap(
              runSpacing: 14,
              children: [
                _Detail(
                  label: '올린 사람',
                  value:
                      file.uploadedByDisplayName ??
                      file.uploadedByUsername ??
                      '-',
                ),
                _Detail(label: '날짜', value: _date(file.createdAt)),
                _Detail(
                  label: '위치',
                  value: file.source == 'chat'
                      ? '#${file.channelName ?? '채팅'}'
                      : '파일함',
                ),
                _Detail(
                  label: '형식',
                  value: file.mimeType ?? 'application/octet-stream',
                ),
              ],
            ),
          ),
          SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: onDownload,
                  icon: Icon(Icons.download_outlined),
                  label: Text('다운로드'),
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onShare,
                  icon: Icon(Icons.ios_share_outlined),
                  label: Text('공유'),
                ),
              ),
            ],
          ),
          if (onFavorite != null || canDelete) ...[
            SizedBox(height: 8),
            Row(
              children: [
                if (onFavorite != null)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onFavorite,
                      icon: Icon(
                        file.isFavorite ? Icons.star : Icons.star_border,
                      ),
                      label: Text(file.isFavorite ? '즐겨찾기 해제' : '즐겨찾기'),
                    ),
                  ),
                if (onFavorite != null && canDelete) SizedBox(width: 8),
                if (canDelete)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onDelete,
                      icon: Icon(
                        Icons.delete_outline,
                        color: context.colors.danger,
                      ),
                      label: Text(
                        '삭제',
                        style: TextStyle(color: context.colors.danger),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    ),
  );
}

class _Detail extends StatelessWidget {
  const _Detail({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: MediaQuery.sizeOf(context).width / 2 - 42,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(color: context.colors.tertiaryText, fontSize: 12),
        ),
        SizedBox(height: 3),
        Text(value, maxLines: 1, overflow: TextOverflow.ellipsis),
      ],
    ),
  );
}
