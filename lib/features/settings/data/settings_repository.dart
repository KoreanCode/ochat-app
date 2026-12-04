import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/api/ochat_api.dart';
import '../../../core/models/ochat_models.dart';
import '../../../core/session/session_api.dart';
import '../domain/notification_preferences.dart';

/// 이 기기의 알림 수신 설정 저장소.
class NotificationPreferencesStore {
  const NotificationPreferencesStore();
  static const _start = 'settings.notifications.start';
  static const _end = 'settings.notifications.end';

  Future<NotificationPreferences> load() async {
    final prefs = await SharedPreferences.getInstance();
    return NotificationPreferences(
      flags: {
        for (final flag in NotificationFlag.values)
          flag: prefs.getBool(flag.key) ?? flag.fallback,
      },
      start: prefs.getString(_start) ?? '09:00',
      end: prefs.getString(_end) ?? '18:00',
    );
  }

  Future<void> setFlag(NotificationFlag flag, bool value) async =>
      (await SharedPreferences.getInstance()).setBool(flag.key, value);

  Future<void> setHours({String? start, String? end}) async {
    final prefs = await SharedPreferences.getInstance();
    if (start != null) await prefs.setString(_start, start);
    if (end != null) await prefs.setString(_end, end);
  }
}

/// 내 프로필과 비밀번호.
class ProfileRepository {
  const ProfileRepository(this._api);
  final SessionApi _api;
  OchatApi get _client => _api.session.api;
  String get _url {
    final url = _api.session.serverUrl;
    if (url == null || url.isEmpty) {
      throw const ApiException('서버 주소가 없습니다.');
    }
    return url;
  }

  Future<OchatUser> rename(String displayName) =>
      _client.updateProfile(_url, displayName: displayName);

  /// [dataUri]는 `data:image/png;base64,...` 형식이다.
  Future<OchatUser> setAvatar(String dataUri) =>
      _client.updateProfile(_url, avatar: dataUri);

  Future<void> changePassword({
    required String current,
    required String next,
  }) =>
      _client.changePassword(_url, currentPassword: current, newPassword: next);
}
