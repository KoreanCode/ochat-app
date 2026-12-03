import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:file_saver/file_saver.dart';
import '../models/ochat_models.dart';
import 'action_dialogs.dart';

class AttachmentView extends StatefulWidget {
  const AttachmentView({
    super.key,
    required this.attachment,
    required this.serverUrl,
    this.cookie,
  });
  final OchatAttachment attachment;
  final String serverUrl;
  final String? cookie;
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
      final uri = Uri.parse(widget.serverUrl).resolve(widget.attachment.url);
      final response = await http.get(
        uri,
        headers: {
          if (widget.cookie != null &&
              uri.origin == Uri.parse(widget.serverUrl).origin)
            'Cookie': widget.cookie!,
        },
      );
      if (response.statusCode != 200) throw Exception();
      if (mounted) setState(() => bytes = response.bodyBytes);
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
          padding: const EdgeInsets.all(16),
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
