import 'package:flutter/material.dart';
import 'native_push.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api/ochat_api.dart';
import '../models/ochat_models.dart';

enum SessionPhase { loading, setup, login, ready, unavailable }

class OchatSession extends ChangeNotifier {
  static const _serverKey = 'ochat.serverUrl';
  static const _cookieKey = 'ochat.sessionCookie';
  OchatSession({OchatApi? api}) : api = api ?? OchatApi();
  final OchatApi api;
  late final NativePush push = NativePush(this);
  ThemeMode themeMode = ThemeMode.dark;
  double textScale = 1;
  bool compact = false;
  Future<void> setAppearance({
    ThemeMode? mode,
    double? scale,
    bool? compactMode,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (mode != null) {
      themeMode = mode;
      await prefs.setString('settings.appearance.theme', mode.name);
    }
    if (scale != null) {
      textScale = scale.clamp(0.85, 1.3).toDouble();
      await prefs.setDouble('settings.appearance.scale', textScale);
    }
    if (compactMode != null) {
      compact = compactMode;
      await prefs.setBool('settings.appearance.compact', compactMode);
    }
    notifyListeners();
  }

  SessionPhase phase = SessionPhase.loading;
  String? serverUrl;
  OchatUser? user;
  bool serverUnavailable = false;
  int revision = 0;
  bool _disposed = false;
  bool _retrying = false;
  bool _current(int value) => !_disposed && value == revision;

  @override
  void dispose() {
    _disposed = true;
    revision++;
    api.dispose();
    push.dispose();
    super.dispose();
  }

  Future<void> restore() async {
    final version = revision;
    await push.initialize();
    final prefs = await SharedPreferences.getInstance();
    if (!_current(version)) return;
    themeMode =
        ThemeMode.values
            .where(
              (v) => v.name == prefs.getString('settings.appearance.theme'),
            )
            .firstOrNull ??
        ThemeMode.dark;
    textScale = (prefs.getDouble('settings.appearance.scale') ?? 1)
        .clamp(0.85, 1.3)
        .toDouble();
    compact = prefs.getBool('settings.appearance.compact') ?? false;
    serverUrl = prefs.getString(_serverKey);
    api.cookie = prefs.getString(_cookieKey);
    if (serverUrl == null || serverUrl!.isEmpty) {
      phase = SessionPhase.setup;
    } else {
      try {
        final restored = await api.currentUser(serverUrl!);
        if (!_current(version)) return;
        user = restored;
        phase = SessionPhase.ready;
      } on ApiUnauthorizedException {
        if (!_current(version)) return;
        api.cookie = null;
        await prefs.remove(_cookieKey);
        if (!_current(version)) return;
        phase = SessionPhase.login;
      } catch (_) {
        if (!_current(version)) return;
        serverUnavailable = true;
        phase = SessionPhase.unavailable;
      }
    }
    if (_current(version)) notifyListeners();
  }

  Future<void> saveServer(String value) async {
    final nextUrl = normalizeServerUrl(value);
    final version = ++revision;
    api.cancelPendingRequests();
    if (serverUrl != null && serverUrl != nextUrl) {
      await push.unregister().catchError((_) {});
      await api.logout(serverUrl!).catchError((_) {});
    }
    if (!_current(version)) return;
    api.cookie = null;
    user = null;
    serverUrl = nextUrl;
    final prefs = await SharedPreferences.getInstance();
    if (!_current(version)) return;
    await prefs.remove(_cookieKey);
    await prefs.setString(_serverKey, serverUrl!);
    if (!_current(version)) return;
    phase = SessionPhase.login;
    serverUnavailable = false;
    notifyListeners();
  }

  Future<void> login(
    String username,
    String password, {
    bool force = false,
  }) async {
    final url = serverUrl;
    if (url == null) throw const ApiException('서버 주소가 없습니다.');
    final version = revision;
    final loggedIn = await api.login(url, username, password, force: force);
    if (!_current(version)) return;
    user = loggedIn;
    serverUnavailable = false;
    final prefs = await SharedPreferences.getInstance();
    if (!_current(version)) return;
    if (api.cookie != null) await prefs.setString(_cookieKey, api.cookie!);
    if (!_current(version)) return;
    phase = SessionPhase.ready;
    await push.sync();
    if (_current(version)) notifyListeners();
  }

  Future<void> changeServer() async {
    final version = ++revision;
    api.cancelPendingRequests();
    await push.unregister().catchError((_) {});
    if (!_current(version)) return;
    api.cookie = null;
    user = null;
    final prefs = await SharedPreferences.getInstance();
    if (!_current(version)) return;
    await prefs.remove(_cookieKey);
    if (!_current(version)) return;
    phase = SessionPhase.setup;
    notifyListeners();
  }

  Future<void> logout() async {
    final version = ++revision;
    api.cancelPendingRequests();
    await push.unregister().catchError((_) {});
    if (serverUrl != null) await api.logout(serverUrl!).catchError((_) {});
    if (!_current(version)) return;
    api.cookie = null;
    user = null;
    serverUnavailable = false;
    final prefs = await SharedPreferences.getInstance();
    if (!_current(version)) return;
    await prefs.remove(_cookieKey);
    if (!_current(version)) return;
    phase = SessionPhase.login;
    notifyListeners();
  }

  void updateUser(OchatUser value) {
    user = value;
    notifyListeners();
  }

  Future<bool> retryServerConnection() async {
    final url = serverUrl;
    if (url == null || url.isEmpty || _retrying) return false;
    _retrying = true;
    final version = revision;
    try {
      final restored = await api.currentUser(url);
      if (!_current(version)) return false;
      user = restored;
      serverUnavailable = false;
      phase = SessionPhase.ready;
      notifyListeners();
      return true;
    } on ApiUnauthorizedException {
      if (_current(version)) await logout();
      return false;
    } catch (_) {
      if (!_current(version)) return false;
      serverUnavailable = true;
      notifyListeners();
      return false;
    } finally {
      _retrying = false;
    }
  }
}

String normalizeServerUrl(String value) {
  var url = value.trim();
  if (!url.startsWith('http://') && !url.startsWith('https://')) {
    url = 'https://$url';
  }
  final uri = Uri.tryParse(url);
  if (uri == null || uri.host.isEmpty) {
    throw const ApiException('올바른 서버 주소를 입력해주세요.');
  }
  return url.replaceFirst(RegExp(r'/+$'), '');
}
