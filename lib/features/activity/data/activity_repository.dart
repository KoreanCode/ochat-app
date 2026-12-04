import '../../../core/models/json_helpers.dart';
import '../../../core/session/session_api.dart';
import '../domain/activity_models.dart';

class NotificationRepository {
  const NotificationRepository(this._api);
  final SessionApi _api;

  Future<List<OchatNotification>> list() async => jsonList(
    (await _api.get('/api/notifications'))['notifications'],
    OchatNotification.fromJson,
  );
  Future<void> markRead(String id) =>
      _api.patch('/api/notifications/${seg(id)}/read');
  Future<void> markAllRead() => _api.post('/api/notifications/read-all');
  Future<void> delete(String id) =>
      _api.delete('/api/notifications/${seg(id)}');
  Future<void> deleteAll() => _api.delete('/api/notifications');
}

class AttendanceRepository {
  const AttendanceRepository(this._api);
  final SessionApi _api;

  Future<AttendanceRecord?> today() async {
    final record = jsonMap((await _api.get('/api/attendance/today'))['record']);
    return record == null ? null : AttendanceRecord.fromJson(record);
  }

  Future<List<AttendanceRecord>> month(
    DateTime month, {
    required bool everyone,
  }) async => jsonList(
    (await _api.get(
      '/api/attendance/${everyone ? 'all' : 'mine'}'
      '?year=${month.year}&month=${month.month}',
    ))['records'],
    AttendanceRecord.fromJson,
  );
  Future<void> clockIn() => _api.post('/api/attendance/clock-in');
  Future<void> clockOut() => _api.post('/api/attendance/clock-out');
}
