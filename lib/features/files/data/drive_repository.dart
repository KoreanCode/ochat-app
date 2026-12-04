import '../../../core/api/ochat_api.dart';
import '../../../core/models/json_helpers.dart';
import '../../../core/models/ochat_models.dart';
import '../../../core/session/session_api.dart';

typedef DriveListing = ({
  List<OchatDriveFolder> folders,
  List<OchatDriveFile> files,
});

/// 파일함 조회와 변경. 항목 종류는 서버 경로와 같은 `file`, `folder`를 쓴다.
class DriveRepository {
  const DriveRepository(this._api);
  final SessionApi _api;
  OchatApi get _client => _api.session.api;
  String get _url => _api.session.serverUrl ?? '';
  String _item(String type, String id) => '/api/drive/${type}s/${seg(id)}';

  /// 최상위 폴더 보기에서 검색어가 없으면 홈 구성을, 그 밖에는 탐색 결과를 준다.
  Future<DriveListing> browse({
    String view = 'folder',
    String? folderId,
    String query = '',
  }) async {
    if (folderId == null && view == 'folder' && query.isEmpty) {
      final home = await _api.get('/api/drive/home');
      return (
        folders: jsonList(home['rootFolders'], OchatDriveFolder.fromJson),
        files: jsonList(home['rootFiles'], OchatDriveFile.fromJson),
      );
    }
    return _client.driveBrowse(
      _url,
      folderId: folderId,
      view: view,
      query: query,
    );
  }

  /// 이동 대상 선택용 폴더 목록(트리를 펼친 순서).
  Future<List<OchatDriveFolder>> folderTree() async {
    final folders = <OchatDriveFolder>[];
    void collect(Object? value) {
      if (value is List) {
        value.forEach(collect);
      } else if (value is Map) {
        folders.add(
          OchatDriveFolder.fromJson(Map<String, dynamic>.from(value)),
        );
        collect(value['children']);
      }
    }

    collect((await _api.get('/api/drive/folders/tree'))['folders']);
    return folders;
  }

  Future<void> upload(
    List<({String name, List<int> bytes})> files, {
    String? folderId,
  }) => _client.uploadDriveFiles(_url, files, folderId: folderId);

  /// 파일 본문. 서버가 준 주소가 같은 서버일 때만 그 주소를 쓴다.
  Future<List<int>> download(OchatDriveFile file) => _client.download(
    _url,
    file.url ?? '',
    fallbackPath: '${_item('file', file.id)}/download',
  );

  Future<void> toggleFavorite(OchatDriveFile file) =>
      _client.toggleDriveFavorite(_url, file);
  Future<void> createFolder(String name, {String? parentId}) =>
      _api.post('/api/drive/folders', {'name': name, 'parentId': parentId});
  Future<void> rename(String type, String id, String name) =>
      _api.patch(_item(type, id), {'name': name});

  /// 휴지통으로 보낸다.
  Future<void> trash(String type, String id) => _api.delete(_item(type, id));
  Future<void> restore(String type, String id) =>
      _api.post('${_item(type, id)}/restore');
  Future<void> deletePermanently(String type, String id) =>
      _api.delete('${_item(type, id)}/permanent');
  Future<void> emptyTrash() => _api.delete('/api/drive/trash');

  /// [targetFolderId]가 null이면 최상위로 옮긴다.
  Future<void> move({
    List<String> fileIds = const [],
    List<String> folderIds = const [],
    String? targetFolderId,
  }) => _api.post('/api/drive/items/move', {
    'fileIds': fileIds,
    'folderIds': folderIds,
    'targetFolderId': targetFolderId,
  });
  Future<void> trashMany({
    List<String> fileIds = const [],
    List<String> folderIds = const [],
  }) => _api.post('/api/drive/items/delete', {
    'fileIds': fileIds,
    'folderIds': folderIds,
  });
}
