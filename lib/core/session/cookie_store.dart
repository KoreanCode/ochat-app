import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 로그인 세션 쿠키의 보관소.
abstract interface class CookieStore {
  Future<String?> read();
  Future<void> write(String cookie);
  Future<void> clear();
}

/// 쿠키를 OS 보안 저장소(iOS Keychain, Android Keystore)에 둔다.
///
/// 예전 버전이 SharedPreferences에 평문으로 저장한 쿠키는 처음 읽을 때 보안
/// 저장소로 옮기고 지운다. 보안 저장소를 쓸 수 없는 기기에서는 새 쿠키를 디스크에
/// 남기지 않으므로 앱을 다시 켜면 로그인이 필요하다.
class SecureCookieStore implements CookieStore {
  SecureCookieStore({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            iOptions: IOSOptions(
              accessibility: KeychainAccessibility.first_unlock,
            ),
          );
  static const key = 'ochat.sessionCookie';
  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() async {
    final secure = await _guard(() => _storage.read(key: key));
    if (secure != null && secure.isNotEmpty) return secure;
    final prefs = await SharedPreferences.getInstance();
    final legacy = prefs.getString(key);
    if (legacy == null || legacy.isEmpty) return null;
    // 옮기는 데 성공했을 때만 평문 사본을 지운다.
    final moved = await _guard(() async {
      await _storage.write(key: key, value: legacy);
      return true;
    });
    if (moved == true) await prefs.remove(key);
    return legacy;
  }

  @override
  Future<void> write(String cookie) async {
    await _guard(() => _storage.write(key: key, value: cookie));
    await (await SharedPreferences.getInstance()).remove(key);
  }

  @override
  Future<void> clear() async {
    await _guard(() => _storage.delete(key: key));
    await (await SharedPreferences.getInstance()).remove(key);
  }

  /// 보안 저장소 오류(잠긴 키 저장소, 지원하지 않는 플랫폼)로 앱이 멈추지 않게 한다.
  Future<T?> _guard<T>(Future<T?> Function() action) async {
    try {
      return await action();
    } catch (error) {
      debugPrint('보안 저장소를 사용할 수 없습니다: ${error.runtimeType}');
      return null;
    }
  }
}
