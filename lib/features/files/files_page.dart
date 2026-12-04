import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/api/ochat_api.dart';
import '../../core/design/ochat_design.dart';
import '../../core/models/ochat_models.dart';
import '../../core/session/ochat_session.dart';
import '../../core/widgets/action_dialogs.dart';
import '../../core/widgets/error_listener.dart';
import '../../core/widgets/option_sheet.dart';
import 'presentation/files_view_model.dart';
import 'share_page.dart';
import 'widgets/file_details_sheet.dart';

class FilesPage extends ConsumerStatefulWidget {
  const FilesPage({
    super.key,
    required this.session,
    this.folderId,
    this.folderName,
  });
  final String? folderId, folderName;
  final OchatSession session;
  @override
  ConsumerState<FilesPage> createState() => _FilesPageState();
}

class _FilesPageState extends ConsumerState<FilesPage> {
  FilesKey get _key => (session: widget.session, folderId: widget.folderId);
  FilesViewModel get _model => ref.read(filesViewModelProvider(_key).notifier);
  FilesState get _state => ref.read(filesViewModelProvider(_key));

  Future<void> _upload() async {
    final picked = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      withData: true,
    );
    if (picked == null) return;
    await _model.upload([
      for (final f in picked.files)
        if (f.bytes != null) (name: f.name, bytes: f.bytes!.toList()),
    ]);
  }

  bool _canDelete(OchatDriveFile file) => _model.canDelete(file);
  Future<void> _favorite(OchatDriveFile file) => _model.toggleFavorite(file);

  Future<List<int>> _downloadBytes(OchatDriveFile file) =>
      _model.download(file);

  String _extension(OchatDriveFile file) {
    final dot = file.filename.lastIndexOf('.');
    return dot == -1 ? '' : file.filename.substring(dot + 1);
  }

  String _nameWithoutExtension(OchatDriveFile file) {
    final dot = file.filename.lastIndexOf('.');
    return dot == -1 ? file.filename : file.filename.substring(0, dot);
  }

  Future<void> _download(OchatDriveFile file) async {
    try {
      await FileSaver.instance.saveFile(
        name: _nameWithoutExtension(file),
        bytes: Uint8List.fromList(await _downloadBytes(file)),
        fileExtension: _extension(file),
        mimeType: MimeType.custom,
        customMimeType: file.mimeType ?? 'application/octet-stream',
      );
      if (mounted) _showError('파일을 저장했습니다.');
    } on ApiException catch (error) {
      if (mounted) _showError(error.message);
    } catch (_) {
      if (mounted) _showError('파일을 저장하지 못했습니다.');
    }
  }

  Future<void> _share(OchatDriveFile file) async {
    try {
      final directory = await getTemporaryDirectory();
      final target = File(
        '${directory.path}/${DateTime.now().microsecondsSinceEpoch}-${file.filename}',
      );
      await target.writeAsBytes(await _downloadBytes(file), flush: true);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(target.path)],
          fileNameOverrides: [file.filename],
        ),
      );
    } on ApiException catch (error) {
      if (mounted) _showError(error.message);
    } catch (_) {
      if (mounted) _showError('파일을 공유하지 못했습니다.');
    }
  }

  Future<void> _delete(OchatDriveFile file) async {
    if (!_canDelete(file)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('파일 삭제'),
        content: Text('‘${file.filename}’ 파일을 삭제할까요?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('삭제'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (await _model.trash('file', file.id) && mounted) Navigator.pop(context);
  }

  void _showDetails(OchatDriveFile file) => showModalBottomSheet<void>(
    context: context,
    backgroundColor: context.colors.surfaceRaised,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (file.source != 'chat')
              ListTile(
                leading: Icon(Icons.manage_accounts_outlined),
                title: Text('공유 설정'),
                onTap: () {
                  Navigator.pop(context);
                  _sharing('file', file.id, file.filename);
                },
              ),
            if (file.source != 'chat')
              ListTile(
                leading: Icon(Icons.more_horiz),
                title: Text('파일 관리'),
                onTap: () {
                  Navigator.pop(context);
                  _actions('file', file.id, file.filename);
                },
              ),
            FileDetailsSheet(
              file: file,
              canDelete: _canDelete(file),
              onClose: () => Navigator.pop(context),
              onDownload: () => _download(file),
              onShare: () => _share(file),
              onFavorite: file.source == 'chat' ? null : () => _favorite(file),
              onDelete: _canDelete(file) ? () => _delete(file) : null,
            ),
          ],
        ),
      ),
    ),
  );

  /// 이동할 폴더를 고른다. 최상위는 빈 문자열, 취소는 null.
  Future<String?> _pickTarget(Set<String> excluding) async {
    final folders = await _model.moveTargets(excluding);
    if (folders == null || !mounted) return null;
    return pickOption<String>(
      context,
      options: ['', for (final folder in folders) folder.id],
      label: (id) => id.isEmpty
          ? '최상위'
          : folders.firstWhere((folder) => folder.id == id).name,
    );
  }

  Future<void> _bulkMove() async {
    final target = await _pickTarget(_state.selectedFolders);
    if (target != null) {
      await _model.moveSelected(target.isEmpty ? null : target);
    }
  }

  void _sharing(String type, String id, String name) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) =>
          SharePage(session: widget.session, type: type, id: id, name: name),
    ),
  );

  Future<void> _createFolder() async {
    final name = await promptText(context, '폴더 이름');
    if (name != null) await _model.createFolder(name);
  }

  Future<void> _actions(String type, String id, String name) async {
    final labels = _state.inTrash
        ? const {'restore': '복원', 'permanent': '영구 삭제'}
        : const {
            'share': '공유 설정',
            'rename': '이름 변경',
            'move': '이동',
            'delete': '삭제',
          };
    final action = await pickOption<String>(
      context,
      options: labels.keys.toList(),
      label: (key) => labels[key]!,
    );
    if (action == null || !mounted) return;
    switch (action) {
      case 'share':
        _sharing(type, id, name);
      case 'rename':
        final value = await promptText(context, '이름 변경', initial: name);
        if (value != null) await _model.rename(type, id, value);
      case 'delete':
        if (await confirmAction(context, '“$name”을 삭제할까요?')) {
          await _model.trash(type, id);
        }
      case 'restore':
        await _model.restore(type, id);
      case 'permanent':
        if (await confirmAction(context, '“$name”을 영구 삭제할까요? 복구할 수 없습니다.')) {
          await _model.deletePermanently(type, id);
        }
      case 'move':
        final target = await _pickTarget({id});
        if (target != null) {
          await _model.move(type, id, target.isEmpty ? null : target);
        }
    }
  }

  void _showError(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

  String _size(int s) {
    if (s < 1024) return '$s B';
    if (s < 1024 * 1024) return '${(s / 1024).toStringAsFixed(1)} KB';
    return '${(s / 1024 / 1024).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final provider = filesViewModelProvider(_key);
    final state = ref.watch(provider);
    final model = ref.read(provider.notifier);
    listenForError(context, ref, provider, (s) => s.error, model.clearError);
    final title = widget.folderName ?? '모든 파일';
    return Column(
      children: [
        if (state.selectedCount > 0)
          Row(
            children: [
              TextButton(
                onPressed: model.clearSelection,
                child: Text('$state.selectedCount개 선택 취소'),
              ),
              TextButton(onPressed: _bulkMove, child: Text('이동')),
              TextButton(
                onPressed: () async {
                  if (await confirmAction(context, '선택한 항목을 삭제할까요?')) {
                    await model.trashSelected();
                  }
                },
                child: Text('삭제'),
              ),
            ],
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Row(
            children: [
              Expanded(child: Text(title, style: OchatText.heading3)),
              IconButton(
                tooltip: '새 폴더',
                icon: Icon(Icons.create_new_folder_outlined),
                onPressed: _createFolder,
              ),
              FilledButton.icon(
                onPressed: state.uploading ? null : _upload,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(44, 36),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
                icon: state.uploading
                    ? SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: context.colors.onPrimary,
                        ),
                      )
                    : Icon(Icons.upload_file, size: 18),
                label: Text('업로드'),
              ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            onChanged: model.setQuery,
            decoration: InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: '파일 검색',
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final view in driveViews.entries)
                Padding(
                  padding: EdgeInsets.all(4),
                  child: Semantics(
                    selected: state.view == view.key,
                    child: TextButton(
                      style: ButtonStyle(
                        splashFactory: NoSplash.splashFactory,
                        overlayColor: const WidgetStatePropertyAll(
                          Colors.transparent,
                        ),
                        backgroundColor: const WidgetStatePropertyAll(
                          Colors.transparent,
                        ),
                        side: const WidgetStatePropertyAll(BorderSide.none),
                        minimumSize: const WidgetStatePropertyAll(Size(44, 48)),
                        foregroundColor: WidgetStatePropertyAll(
                          state.view == view.key
                              ? context.colors.primary
                              : context.colors.secondaryText,
                        ),
                        textStyle: WidgetStatePropertyAll(
                          TextStyle(
                            fontWeight: state.view == view.key
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                      onPressed: () => model.setView(view.key),
                      child: Text(view.value),
                    ),
                  ),
                ),
              if (state.inTrash)
                TextButton(
                  onPressed: () async {
                    if (await confirmAction(context, '휴지통을 영구 삭제할까요?')) {
                      await model.emptyTrash();
                    }
                  },
                  child: Text('비우기'),
                ),
            ],
          ),
        ),
        SizedBox(height: 12),
        Expanded(
          child: state.loading
              ? Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: model.load,
                  child: ListView(
                    padding: EdgeInsets.all(12),
                    children: [
                      for (final folder in state.folders)
                        Card(
                          margin: EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            onTap: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) => Scaffold(
                                    appBar: AppBar(title: Text(folder.name)),
                                    body: FilesPage(
                                      session: widget.session,
                                      folderId: folder.id,
                                      folderName: folder.name,
                                    ),
                                  ),
                                ),
                              );
                              await model.load();
                            },
                            leading: Icon(
                              Icons.folder_outlined,
                              color: context.colors.primary,
                            ),
                            onLongPress: () => model.toggleFolder(folder.id),
                            selected: state.selectedFolders.contains(folder.id),
                            title: Text(folder.name),
                            trailing: IconButton(
                              tooltip: '폴더 메뉴',
                              icon: Icon(Icons.more_horiz),
                              onPressed: () =>
                                  _actions('folder', folder.id, folder.name),
                            ),
                          ),
                        ),
                      for (final file in state.files)
                        Card(
                          margin: EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            onTap: () => state.selectedCount > 0
                                ? model.toggleFile(file.id)
                                : _showDetails(file),
                            onLongPress: () => model.toggleFile(file.id),
                            selected: state.selectedFiles.contains(file.id),
                            leading: Icon(
                              file.mimeType?.startsWith('image/') == true
                                  ? Icons.image_outlined
                                  : Icons.insert_drive_file_outlined,
                              color: context.colors.secondaryText,
                            ),
                            title: Text(file.filename),
                            subtitle: Text(
                              _size(file.size),
                              style: TextStyle(
                                color: context.colors.tertiaryText,
                              ),
                            ),
                            trailing: IconButton(
                              onPressed: file.source == 'chat'
                                  ? null
                                  : () => _favorite(file),
                              icon: Icon(
                                file.isFavorite
                                    ? Icons.star
                                    : Icons.star_border,
                                color: file.isFavorite
                                    ? context.colors.primary
                                    : context.colors.tertiaryText,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}
