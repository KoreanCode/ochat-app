import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/ochat_models.dart';
import '../../../core/presentation/session_guard.dart';
import '../../../core/session/ochat_session.dart';
import '../../../core/session/session_api.dart';
import '../../../core/session/session_providers.dart';
import '../data/drive_repository.dart';

final driveRepositoryProvider = Provider.autoDispose
    .family<DriveRepository, OchatSession>((ref, session) {
      ref.watch(sessionIdentityProvider(session));
      return DriveRepository(SessionApi(session));
    });

/// [folderId]가 null이면 최상위다.
typedef FilesKey = ({OchatSession session, String? folderId});

final filesViewModelProvider = NotifierProvider.autoDispose
    .family<FilesViewModel, FilesState, FilesKey>(FilesViewModel.new);

/// 파일함 보기 종류(서버 `view` 값)와 화면 이름.
const driveViews = {
  'folder': '전체',
  'recent': '최근',
  'mine': '내 파일',
  'chat': '채팅 첨부',
  'favorites': '즐겨찾기',
  'shared': '공유받은 파일',
  'trash': '휴지통',
};

class FilesState {
  const FilesState({
    this.folders = const [],
    this.files = const [],
    this.loading = true,
    this.uploading = false,
    this.query = '',
    this.view = 'folder',
    this.selectedFiles = const {},
    this.selectedFolders = const {},
    this.error,
  });
  final List<OchatDriveFolder> folders;
  final List<OchatDriveFile> files;
  final bool loading;
  final bool uploading;
  final String query;

  /// [driveViews]의 키.
  final String view;
  final Set<String> selectedFiles;
  final Set<String> selectedFolders;

  /// 한 번 보여 주고 지우는 오류 문구.
  final String? error;
  int get selectedCount => selectedFiles.length + selectedFolders.length;
  bool get inTrash => view == 'trash';

  FilesState copyWith({
    List<OchatDriveFolder>? folders,
    List<OchatDriveFile>? files,
    bool? loading,
    bool? uploading,
    String? query,
    String? view,
    Set<String>? selectedFiles,
    Set<String>? selectedFolders,
    String? error,
    bool clearError = false,
  }) => FilesState(
    folders: folders ?? this.folders,
    files: files ?? this.files,
    loading: loading ?? this.loading,
    uploading: uploading ?? this.uploading,
    query: query ?? this.query,
    view: view ?? this.view,
    selectedFiles: selectedFiles ?? this.selectedFiles,
    selectedFolders: selectedFolders ?? this.selectedFolders,
    error: clearError ? null : error ?? this.error,
  );
}

class FilesViewModel extends AutoDisposeFamilyNotifier<FilesState, FilesKey>
    with SessionGuard<FilesState, FilesKey> {
  late DriveRepository _drive;
  int _loadVersion = 0;

  @override
  OchatSession get session => arg.session;

  @override
  FilesState build(FilesKey arg) {
    _drive = ref.watch(driveRepositoryProvider(arg.session));
    bind();
    scheduleMicrotask(() {
      if (alive) unawaited(load());
    });
    return const FilesState();
  }

  @override
  void reportError(String message) => state = state.copyWith(error: message);
  void clearError() => state = state.copyWith(clearError: true);

  Future<void> load() async {
    if (session.serverUrl == null) return;
    final version = ++_loadVersion;
    state = state.copyWith(loading: true);
    await attempt(() async {
      final data = await _drive.browse(
        folderId: arg.folderId,
        view: state.view,
        query: state.query,
      );
      if (alive && version == _loadVersion) {
        state = state.copyWith(folders: data.folders, files: data.files);
      }
    });
    if (alive && version == _loadVersion) {
      state = state.copyWith(loading: false);
    }
  }

  void setQuery(String value) {
    state = state.copyWith(query: value.trim());
    unawaited(load());
  }

  void setView(String value) {
    state = state.copyWith(view: value);
    unawaited(load());
  }

  void toggleFile(String id) =>
      state = state.copyWith(selectedFiles: _toggled(state.selectedFiles, id));
  void toggleFolder(String id) => state = state.copyWith(
    selectedFolders: _toggled(state.selectedFolders, id),
  );
  void clearSelection() => state = state.copyWith(
    selectedFiles: const {},
    selectedFolders: const {},
  );
  Set<String> _toggled(Set<String> current, String id) =>
      current.contains(id) ? ({...current}..remove(id)) : {...current, id};

  /// 채팅 첨부는 지울 수 없다. 관리자이거나 올린 사람만 지울 수 있다.
  bool canDelete(OchatDriveFile file) {
    final user = session.user;
    final role = user?.role?.toLowerCase();
    final isAdmin = role == 'master' || role == 'sub-master';
    return file.source != 'chat' &&
        (isAdmin ||
            (user?.username.isNotEmpty == true &&
                user!.username == file.uploadedByUsername));
  }

  /// 변경 요청을 보내고 목록을 다시 불러온다. 성공하면 true.
  Future<bool> _mutate(Future<void> Function() action) => attempt(() async {
    await action();
    if (alive) await load();
  });

  Future<void> upload(List<({String name, List<int> bytes})> files) async {
    if (files.isEmpty || state.uploading) return;
    state = state.copyWith(uploading: true);
    await _mutate(() => _drive.upload(files, folderId: arg.folderId));
    if (alive) state = state.copyWith(uploading: false);
  }

  /// 파일 본문. 실패하면 예외를 그대로 던진다(저장, 공유 화면이 문구를 정한다).
  Future<List<int>> download(OchatDriveFile file) => _drive.download(file);

  Future<bool> toggleFavorite(OchatDriveFile file) =>
      _mutate(() => _drive.toggleFavorite(file));
  Future<bool> createFolder(String name) =>
      _mutate(() => _drive.createFolder(name, parentId: arg.folderId));
  Future<bool> rename(String type, String id, String name) =>
      _mutate(() => _drive.rename(type, id, name));
  Future<bool> trash(String type, String id) =>
      _mutate(() => _drive.trash(type, id));
  Future<bool> restore(String type, String id) =>
      _mutate(() => _drive.restore(type, id));
  Future<bool> deletePermanently(String type, String id) =>
      _mutate(() => _drive.deletePermanently(type, id));
  Future<bool> emptyTrash() => _mutate(_drive.emptyTrash);

  /// [targetFolderId]가 null이면 최상위로 옮긴다.
  Future<bool> move(String type, String id, String? targetFolderId) => _mutate(
    () => _drive.move(
      fileIds: type == 'file' ? [id] : const [],
      folderIds: type == 'folder' ? [id] : const [],
      targetFolderId: targetFolderId,
    ),
  );

  Future<void> moveSelected(String? targetFolderId) async {
    final ok = await _mutate(
      () => _drive.move(
        fileIds: state.selectedFiles.toList(),
        folderIds: state.selectedFolders.toList(),
        targetFolderId: targetFolderId,
      ),
    );
    if (ok && alive) clearSelection();
  }

  Future<void> trashSelected() async {
    final ok = await _mutate(
      () => _drive.trashMany(
        fileIds: state.selectedFiles.toList(),
        folderIds: state.selectedFolders.toList(),
      ),
    );
    if (ok && alive) clearSelection();
  }

  /// 이동 대상 폴더 목록. [excluding]은 자기 자신으로 옮기지 않게 뺀다.
  /// 실패하면 null.
  Future<List<OchatDriveFolder>?> moveTargets(Set<String> excluding) async {
    List<OchatDriveFolder>? result;
    await attempt(() async {
      result = (await _drive.folderTree())
          .where((folder) => !excluding.contains(folder.id))
          .toList();
    });
    return result;
  }
}
