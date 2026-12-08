import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:file_saver/file_saver.dart';
import '../models/ochat_models.dart';
import '../session/ochat_session.dart';
import '../design/ochat_design.dart';
import 'action_dialogs.dart';

class AttachmentView extends StatefulWidget {
  const AttachmentView({
    super.key,
    required this.attachment,
    required this.session,
  });
  final OchatAttachment attachment;
  final OchatSession session;
  @override
  State<AttachmentView> createState() => _AttachmentViewState();
}

class _AttachmentViewState extends State<AttachmentView> {
  Uint8List? bytes;
  String? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final url = widget.attachment.url;
      final loaded = Uint8List.fromList(
        await widget.session.api.download(
          widget.session.serverUrl ?? '',
          url.startsWith('http://') || url.startsWith('https://')
              ? url
              : '/${url.replaceFirst(RegExp(r'^/+'), '')}',
        ),
      );
      if (mounted) setState(() => bytes = loaded);
    } catch (_) {
      if (mounted) setState(() => error = '첨부 파일을 불러오지 못했습니다.');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.attachment.filename)),
    body: Column(
      children: [
        Expanded(
          child: Center(
            child: error != null
                ? TextButton(onPressed: load, child: Text(error!))
                : bytes == null
                ? const CircularProgressIndicator()
                : widget.attachment.mimeType.startsWith('image/')
                ? InteractiveViewer(
                    child: Image.memory(
                      bytes!,
                      errorBuilder: (_, e, s) =>
                          const Text('미리보기를 표시할 수 없습니다.'),
                    ),
                  )
                : const Icon(Icons.insert_drive_file_outlined, size: 64),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(OchatSpace.x4),
          child: FilledButton.icon(
            onPressed: bytes == null
                ? null
                : () async {
                    try {
                      final name = widget.attachment.filename;
                      final dot = name.lastIndexOf('.');
                      await FileSaver.instance.saveFile(
                        name: dot > 0 ? name.substring(0, dot) : name,
                        bytes: bytes,
                        fileExtension: dot > 0 ? name.substring(dot + 1) : '',
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('파일을 저장했습니다.')),
                        );
                      }
                    } catch (e) {
                      if (context.mounted) showFailure(context, e);
                    }
                  },
            icon: const Icon(Icons.download),
            label: const Text('다운로드'),
          ),
        ),
      ],
    ),
  );
}
