import '../../../core/models/json_helpers.dart';
import '../../../core/models/ochat_models.dart';
import '../../../core/session/session_api.dart';
import '../domain/admin_models.dart';

class AdminRepository {
  const AdminRepository(this._api);
  final SessionApi _api;

  Future<List<OchatUser>> users() async => jsonList(
    (await _api.get('/api/admin/users'))['users'],
    OchatUser.fromJson,
  );
  Future<List<AuditLogEntry>> auditLogs() async => jsonList(
    (await _api.get('/api/admin/audit-logs'))['logs'],
    AuditLogEntry.fromJson,
  );
  Future<List<OchatChannel>> channels() async => jsonList(
    (await _api.get('/api/channels'))['channels'],
    OchatChannel.fromJson,
  );

  /// [username]이 비어 있으면 서버 전체 사용량.
  Future<StorageSnapshot> storage(
    String username,
  ) async => StorageSnapshot.fromJson(
    jsonMap(
          (await _api.get(
            '/api/admin/storage${username.isEmpty ? '' : '?username=${seg(username)}'}',
          ))['storage'],
        ) ??
        const {},
  );

  Future<void> createUser({
    required String username,
    required String displayName,
    required String password,
  }) => _api.post('/api/admin/create-user', {
    'username': username,
    'displayName': displayName,
    'password': password,
    'role': 'user',
  });
  Future<void> resetPassword(String username, String newPassword) => _api.post(
    '/api/admin/users/${seg(username)}/reset-password',
    {'newPassword': newPassword},
  );
  Future<void> changeRole(String username, String role) =>
      _api.put('/api/admin/users/${seg(username)}/role', {'role': role});
  Future<void> kick(String username) =>
      _api.post('/api/admin/kick/${seg(username)}');
  Future<void> deleteUser(String username) =>
      _api.delete('/api/admin/users/${seg(username)}');
  Future<void> deleteChannel(String id) =>
      _api.delete('/api/admin/channels/${seg(id)}');
}

class ServerStatusRepository {
  const ServerStatusRepository(this._api);
  final SessionApi _api;

  /// 항목 하나가 실패해도 나머지는 계속 확인한다.
  Future<List<ServerCheck>> checks() async => [
    await _check('서버 연결', '/api/health', (_) => '정상'),
    await _check(
      'AI 비서',
      '/api/ai/status',
      (d) => d['available'] == true ? '${d['provider']} 사용 가능' : '서버에서 설정 필요',
    ),
    await _check('서버 코드', '/api/server-code', (d) {
      final code = d['code']?.toString() ?? '';
      return code.isNotEmpty ? code : '사용하지 않음';
    }),
    await _check('알림 공개키', '/.well-known/ochat-push.json', (_) => '정상'),
  ];

  Future<void> refreshAi() => _api.post('/api/ai/refresh');

  Future<ServerCheck> _check(
    String label,
    String path,
    String Function(Map<String, dynamic>) describe,
  ) async {
    try {
      return ServerCheck(label, describe(await _api.get(path)));
    } catch (_) {
      return ServerCheck(label, '확인 불가');
    }
  }
}
