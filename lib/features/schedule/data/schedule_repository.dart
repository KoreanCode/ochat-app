import '../../../core/api/ochat_api.dart';
import '../../../core/models/ochat_models.dart';
import '../../../core/session/session_api.dart';

/// 내 일정 조회와 저장, 삭제. 시각은 서버에 UTC ISO 8601로 보낸다.
class ScheduleRepository {
  const ScheduleRepository(this._api);
  final SessionApi _api;
  OchatApi get _client => _api.session.api;
  String get _url {
    final url = _api.session.serverUrl;
    if (url == null || url.isEmpty) {
      throw const ApiException('서버 주소가 없습니다.');
    }
    return url;
  }

  /// 시작 시각이 빠른 순서.
  Future<List<OchatSchedule>> mine() async =>
      (await _client.mySchedules(_url))
        ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));

  /// [id]가 있으면 수정, 없으면 새로 만든다.
  Future<OchatSchedule> save({
    String? id,
    required String content,
    required DateTime scheduledAt,
    required DateTime endAt,
    required String channelId,
  }) => _client.saveSchedule(
    _url,
    id: id,
    content: content,
    scheduledAt: scheduledAt,
    endAt: endAt,
    channelId: channelId,
  );

  Future<void> delete(String id) => _client.deleteSchedule(_url, id);
}
