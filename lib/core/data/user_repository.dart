import '../models/json_helpers.dart';
import '../models/ochat_models.dart';
import '../session/session_api.dart';

/// 여러 기능이 함께 쓰는 사용자 조회.
class UserRepository {
  const UserRepository(this._api);
  final SessionApi _api;

  /// 초대, 공유 대상 목록. AI 비서 계정은 뺀다.
  Future<List<OchatUser>> people() async => (await all())
      .where((user) => user.username != aiAssistantUsername)
      .toList();

  Future<List<OchatUser>> all() async => jsonList(
    (await _api.get('/api/users'))['users'],
    OchatUser.fromJson,
  ).where((user) => user.username.isNotEmpty).toList();

  /// 최신 프로필 사진(data URL 또는 경로). 없으면 null.
  Future<String?> avatar(String username) async => jsonStringOrNull(
    (await _api.get('/api/users/${seg(username)}/avatar'))['avatar'],
  );
}

const aiAssistantUsername = 'ai-assistant';
