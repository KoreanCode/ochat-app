import '../../../core/session/session_api.dart';
import '../domain/share_models.dart';

/// 파일함 항목(파일 또는 폴더) 하나의 공유 설정.
class ShareRepository {
  ShareRepository(this._api, {required String type, required String id})
    : _base = '/api/drive/items/$type/${seg(id)}';
  final SessionApi _api;
  final String _base;

  Future<ShareSettings> load() async =>
      ShareSettings.fromJson(await _api.get('$_base/permissions'));
  Future<void> setGeneralAccess(String mode) =>
      _api.put('$_base/general-access', {'mode': mode});
  Future<void> setUserRole(String username, String role) =>
      _api.put('$_base/permissions/user/${seg(username)}', {'role': role});
  Future<void> removeUser(String username) =>
      _api.delete('$_base/permissions/user/${seg(username)}');
  Future<void> transferOwner(String username) =>
      _api.post('$_base/transfer-owner', {'username': username});
}
