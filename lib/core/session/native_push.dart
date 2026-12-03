import 'dart:io';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'ochat_session.dart';

class NativePush {
  static const channel = MethodChannel('ochat/push');
  final OchatSession session;
  NativePush(this.session);
  String? token;
  bool _disposed = false;
  bool _initialized = false;
  void dispose() {
    _disposed = true;
    onOpenChannel = null;
    if (_initialized) channel.setMethodCallHandler(null);
  }

  String status = '아직 등록하지 않음';
  void Function(String)? onOpenChannel;
  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    if (_disposed) return;
    token = prefs.getString('nativePush.token');
    _initialized = true;
    channel.setMethodCallHandler((call) async {
      if (_disposed) return;
      if (call.method == 'token') {
        token = call.arguments as String;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('nativePush.token', token!);
        await sync();
      }
      if (call.method == 'error') status = call.arguments.toString();
      if (call.method == 'open' && call.arguments is Map) {
        final id = (call.arguments as Map)['channelId'];
        if (id != null) onOpenChannel?.call(id.toString());
      }
    });
  }

  Future<void> openPending() async {
    try {
      final id = await channel.invokeMethod<String>('pending');
      if (id != null && id.isNotEmpty) onOpenChannel?.call(id);
    } on MissingPluginException {
      // Desktop and widget tests do not register the mobile platform channel.
    } on PlatformException {
      // Opening the app normally does not require a pending notification.
    }
  }

  Future<void> register() async {
    if (!Platform.isIOS && !Platform.isAndroid) {
      status = '이 플랫폼의 푸시 설정이 필요합니다.';
      return;
    }
    try {
      final granted = await channel.invokeMethod<bool>('register');
      status = granted == true ? '기기 토큰 등록 중' : '기기 설정에서 알림 권한을 허용해주세요.';
    } on PlatformException catch (e) {
      status = e.message ?? '기기 등록 실패';
    } on MissingPluginException {
      status = '네이티브 빌드가 필요합니다.';
    }
  }

  Future<void> sync() async {
    if (_disposed) return;
    if (token == null || session.serverUrl == null || session.user == null) {
      return;
    }
    final p = await SharedPreferences.getInstance();
    try {
      final result = await session.api.request(
        session.serverUrl!,
        '/api/push/register',
        method: 'POST',
        body: {
          'token': token,
          'platform': Platform.isIOS ? 'ios' : 'android',
          'appId': Platform.isIOS
              ? 'com.orangefactory.ochatApp'
              : 'com.orangefactory.ochat_app',
          'preferences': {
            'enabled': p.getBool('settings.notifications.enabled') ?? true,
            'sound': p.getBool('settings.notifications.sound') ?? true,
            'mention': p.getBool('settings.notifications.mentions') ?? true,
            'dm': p.getBool('settings.notifications.dm') ?? true,
            'channel': p.getBool('settings.notifications.channel') ?? false,
            'dndEnabled': p.getBool('settings.notifications.dnd') ?? false,
            'scheduleStart':
                p.getString('settings.notifications.start') ?? '09:00',
            'scheduleEnd': p.getString('settings.notifications.end') ?? '18:00',
            'timezoneOffsetMinutes': -DateTime.now().timeZoneOffset.inMinutes,
          },
        },
      );
      status = result['configured'] == true
          ? '서버 등록 완료'
          : '기기 등록 완료 · 서버 푸시 설정 필요';
    } catch (_) {
      status = '서버 등록 실패 · 다시 시도해주세요.';
    }
  }

  Future<void> unregister() async {
    if (token == null || session.serverUrl == null) return;
    await session.api.request(
      session.serverUrl!,
      '/api/push/register',
      method: 'DELETE',
      body: {'token': token, 'platform': Platform.isIOS ? 'ios' : 'android'},
    );
    token = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('nativePush.token');
  }
}
