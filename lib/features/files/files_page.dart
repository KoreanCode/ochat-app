import 'dart:io';
import '../../core/widgets/action_dialogs.dart';
import 'share_page.dart';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/api/ochat_api.dart';
import '../../core/design/ochat_design.dart';
import '../../core/models/ochat_models.dart';
import '../../core/session/ochat_session.dart';

class FilesPage extends StatefulWidget {
  const FilesPage({
    super.key,
    required this.session,
    this.folderId,
    this.folderName,
  });
  final String? folderId, folderName;
  final OchatSession session;
  @override
  State<FilesPage> createState() => _FilesPageState();
}

class _FilesPageState extends State<FilesPage> {
  List<OchatDriveFolder> _folders = [];
  List<OchatDriveFile> _files = [];
  bool _loading = true, _uploading = false;
  String _query = '';
  String _view = 'folder';
  final Set<String> _selectedFiles = {};
  final Set<String> _selectedFolders = {};
  int get _selectedCount => _selectedFiles.length + _selectedFolders.length;
  int _requestId = 0;
  String? _folderId;
  String _title = '모든 파일';
  @override
  void initState() {
    super.initState();
    _folderId = widget.folderId;
    _title = widget.folderName ?? _title;
    _load();
  }

  Future<void> _load() async {
    final url = widget.session.serverUrl;
    if (url == null) return;
    final requestId = ++_requestId;
    setState(() => _loading = true);
    try {
      if (_folderId == null && _view == 'folder' && _query.isEmpty) {
        final home = await widget.session.api.request(url, '/api/drive/home');
        if (mounted && requestId == _requestId) {
          setState(() {
            _folders = (home['rootFolders'] as List? ?? [])
                .map(
                  (v) =>
                      OchatDriveFolder.fromJson(Map<String, dynamic>.from(v)),
                )
                .toList();
            _files = (home['rootFiles'] as List? ?? [])
                .map(
                  (v) => OchatDriveFile.fromJson(Map<String, dynamic>.from(v)),
                )
                .toList();
          });
        }
        return;
      }
      final data = await widget.session.api.driveBrowse(
        url,
        folderId: _folderId,
        view: _view,
        query: _query,
      );
      if (mounted && requestId == _requestId) {
        setState(() {
          _folders = data.folders;
          _files = data.files;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted && requestId == _requestId) setState(() => _loading = false);
    }
  }

  Future<void> _upload() async {
    final picked = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      withData: true,
    );
    if (picked == null) return;
    final files = picked.files
        .where((f) => f.bytes != null)
        .map((f) => (name: f.name, bytes: f.bytes!.toList()))
        .toList();
    if (files.isEmpty) return;
    setState(() => _uploading = true);
    try {
      await widget.session.api.uploadDriveFiles(
        widget.session.serverUrl!,
        files,
        folderId: _folderId,
      );
      await _load();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _favorite(OchatDriveFile file) async {
    try {
      await widget.session.api.toggleDriveFavorite(
        widget.session.serverUrl!,
        file,
      );
      _load();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  bool _canDelete(OchatDriveFile file) {
    final user = widget.session.user;
    final role = user?.role?.toLowerCase();
    final isAdmin = role == 'master' || role == 'sub-master';
    return file.source != 'chat' &&
        (isAdmin ||
            (user?.username.isNotEmpty == true &&
                user!.username == file.uploadedByUsername));
  }

  String _downloadUrl(OchatDriveFile file) {
    final url = file.url;
    if (url != null && url.startsWith('/')) {
      return '${widget.session.serverUrl}$url';
    }
    if (url != null &&
        Uri.tryParse(url)?.origin ==
            Uri.parse(widget.session.serverUrl!).origin) {
      return url;
    }
    return '${widget.session.serverUrl}/api/drive/files/${Uri.encodeComponent(file.id)}/download';
  }

  Future<List<int>> _downloadBytes(OchatDriveFile file) async {
    final response = await http.get(
      Uri.parse(_downloadUrl(file)),
      headers: widget.session.api.headers,
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException('파일을 다운로드하지 못했습니다.');
    }
    return response.bodyBytes;
  }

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
    if (!_canDelete(file) || widget.session.serverUrl == null) return;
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
    try {
      await widget.session.api.deleteDriveFile(
        widget.session.serverUrl!,
        file.id,
      );
      if (mounted) Navigator.pop(context);
      await _load();
    } on ApiException catch (error) {
      if (mounted) _showError(error.message);
    }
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
            _FileDetailsSheet(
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

  Future<void> _bulkMove() async {
    try {
      final tree = await widget.session.api.request(
        widget.session.serverUrl!,
        '/api/drive/folders/tree',
      );
      final folders = <Map>[];
      void collect(dynamic value) {
        if (value is List) {
          for (final v in value) {
            collect(v);
          }
        } else if (value is Map) {
          if (!_selectedFolders.contains(value['id'])) folders.add(value);
          collect(value['children']);
        }
      }

      collect(tree['folders']);
      if (!mounted) return;
      final target = await showModalBottomSheet<String>(
        context: context,
        builder: (context) => SafeArea(
          top: false,
          child: ListView(
            children: [
              ListTile(
                title: Text('최상위'),
                onTap: () => Navigator.pop(context, ''),
              ),
              for (final folder in folders)
                ListTile(
                  title: Text(folder['name'].toString()),
                  onTap: () => Navigator.pop(context, folder['id'].toString()),
                ),
            ],
          ),
        ),
      );
      if (target == null) return;
      await _mutate('/api/drive/items/move', 'POST', {
        'fileIds': _selectedFiles.toList(),
        'folderIds': _selectedFolders.toList(),
        'targetFolderId': target.isEmpty ? null : target,
      });
      if (mounted) {
        setState(() {
          _selectedFiles.clear();
          _selectedFolders.clear();
        });
      }
    } catch (e) {
      if (mounted) showFailure(context, e);
    }
  }

  void _sharing(String type, String id, String name) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) =>
          SharePage(session: widget.session, type: type, id: id, name: name),
    ),
  );
  Future<void> _mutate(
    String path,
    String method, [
    Map<String, dynamic>? body,
  ]) async {
    try {
      await widget.session.api.request(
        widget.session.serverUrl!,
        path,
        method: method,
        body: body,
      );
      await _load();
    } catch (e) {
      if (mounted) showFailure(context, e);
    }
  }

  Future<void> _createFolder() async {
    final name = await promptText(context, '폴더 이름');
    if (name != null) {
      await _mutate('/api/drive/folders', 'POST', {
        'name': name,
        'parentId': _folderId,
      });
    }
  }

  Future<void> _actions(String type, String id, String name) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final entry
                in (_view == 'trash'
                        ? {'restore': '복원', 'permanent': '영구 삭제'}
                        : {
                            'share': '공유 설정',
                            'rename': '이름 변경',
                            'move': '이동',
                            'delete': '삭제',
                          })
                    .entries)
              ListTile(
                title: Text(entry.value),
                onTap: () => Navigator.pop(context, entry.key),
              ),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;
    final base = '/api/drive/${type}s/${Uri.encodeComponent(id)}';
    if (action == 'share') {
      _sharing(type, id, name);
      return;
    }
    if (action == 'rename') {
      final value = await promptText(context, '이름 변경', initial: name);
      if (value != null) await _mutate(base, 'PATCH', {'name': value});
    }
    if (mounted &&
        action == 'delete' &&
        await confirmAction(context, '“$name”을 삭제할까요?')) {
      await _mutate(base, 'DELETE');
    }
    if (action == 'restore') await _mutate('$base/restore', 'POST');
    if (mounted &&
        action == 'permanent' &&
        await confirmAction(context, '“$name”을 영구 삭제할까요? 복구할 수 없습니다.')) {
      await _mutate('$base/permanent', 'DELETE');
    }
    if (action == 'move') {
      try {
        final tree = await widget.session.api.request(
          widget.session.serverUrl!,
          '/api/drive/folders/tree',
        );
        final folders = <Map>[];
        void collect(dynamic value) {
          if (value is List) {
            for (final v in value) {
              collect(v);
            }
          } else if (value is Map) {
            if (value['id'] != id) folders.add(value);
            collect(value['children']);
          }
        }

        collect(tree['folders']);
        if (!mounted) return;
        final target = await showModalBottomSheet<String>(
          context: context,
          builder: (context) => ListView(
            children: [
              ListTile(
                title: Text('최상위'),
                onTap: () => Navigator.pop(context, ''),
              ),
              for (final f in folders)
                ListTile(
                  title: Text(f['name'].toString()),
                  onTap: () => Navigator.pop(context, f['id'].toString()),
                ),
            ],
          ),
        );
        if (target != null) {
          await _mutate('/api/drive/items/move', 'POST', {
            'fileIds': type == 'file' ? [id] : [],
            'folderIds': type == 'folder' ? [id] : [],
            'targetFolderId': target.isEmpty ? null : target,
          });
        }
      } catch (e) {
        if (mounted) showFailure(context, e);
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
  Widget build(BuildContext context) => Column(
    children: [
      if (_selectedCount > 0)
        Row(
          children: [
            TextButton(
              onPressed: () => setState(() {
                _selectedFiles.clear();
                _selectedFolders.clear();
              }),
              child: Text('$_selectedCount개 선택 취소'),
            ),
            TextButton(onPressed: _bulkMove, child: Text('이동')),
            TextButton(
              onPressed: () async {
                if (await confirmAction(context, '선택한 항목을 삭제할까요?')) {
                  await _mutate('/api/drive/items/delete', 'POST', {
                    'fileIds': _selectedFiles.toList(),
                    'folderIds': _selectedFolders.toList(),
                  });
                  if (mounted) {
                    setState(() {
                      _selectedFiles.clear();
                      _selectedFolders.clear();
                    });
                  }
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
            Expanded(child: Text(_title, style: OchatText.heading3)),
            IconButton(
              tooltip: '새 폴더',
              icon: Icon(Icons.create_new_folder_outlined),
              onPressed: _createFolder,
            ),
            FilledButton.icon(
              onPressed: _uploading ? null : _upload,
              style: FilledButton.styleFrom(
                minimumSize: const Size(44, 36),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              icon: _uploading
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
          onChanged: (v) {
            _query = v.trim();
            _load();
          },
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
            for (final view in {
              'folder': '전체',
              'recent': '최근',
              'mine': '내 파일',
              'chat': '채팅 첨부',
              'favorites': '즐겨찾기',
              'shared': '공유받은 파일',
              'trash': '휴지통',
            }.entries)
              Padding(
                padding: EdgeInsets.all(4),
                child: Semantics(
                  selected: _view == view.key,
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
                        _view == view.key
                            ? context.colors.primary
                            : context.colors.secondaryText,
                      ),
                      textStyle: WidgetStatePropertyAll(
                        TextStyle(
                          fontWeight: _view == view.key
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ),
                    onPressed: () {
                      setState(() => _view = view.key);
                      _load();
                    },
                    child: Text(view.value),
                  ),
                ),
              ),
            if (_view == 'trash')
              TextButton(
                onPressed: () async {
                  if (await confirmAction(context, '휴지통을 영구 삭제할까요?')) {
                    await _mutate('/api/drive/trash', 'DELETE');
                  }
                },
                child: Text('비우기'),
              ),
          ],
        ),
      ),
      SizedBox(height: 12),
      Expanded(
        child: _loading
            ? Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: EdgeInsets.all(12),
                  children: [
                    for (final folder in _folders)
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
                            _load();
                          },
                          leading: Icon(
                            Icons.folder_outlined,
                            color: context.colors.primary,
                          ),
                          onLongPress: () => setState(
                            () => _selectedFolders.contains(folder.id)
                                ? _selectedFolders.remove(folder.id)
                                : _selectedFolders.add(folder.id),
                          ),
                          selected: _selectedFolders.contains(folder.id),
                          title: Text(folder.name),
                          trailing: IconButton(
                            tooltip: '폴더 메뉴',
                            icon: Icon(Icons.more_horiz),
                            onPressed: () =>
                                _actions('folder', folder.id, folder.name),
                          ),
                        ),
                      ),
                    for (final file in _files)
                      Card(
                        margin: EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          onTap: () => _selectedCount > 0
                              ? setState(
                                  () => _selectedFiles.contains(file.id)
                                      ? _selectedFiles.remove(file.id)
                                      : _selectedFiles.add(file.id),
                                )
                              : _showDetails(file),
                          onLongPress: () => setState(
                            () => _selectedFiles.contains(file.id)
                                ? _selectedFiles.remove(file.id)
                                : _selectedFiles.add(file.id),
                          ),
                          selected: _selectedFiles.contains(file.id),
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
                              file.isFavorite ? Icons.star : Icons.star_border,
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

class _FileDetailsSheet extends StatelessWidget {
  const _FileDetailsSheet({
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
