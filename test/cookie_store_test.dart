import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ochat_app/core/session/cookie_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const key = SecureCookieStore.key;

  test('legacy plain cookie moves to secure storage on first read', () async {
    SharedPreferences.setMockInitialValues({key: 'connect.sid=old'});
    FlutterSecureStorage.setMockInitialValues({});
    final store = SecureCookieStore();
    expect(await store.read(), 'connect.sid=old');
    expect((await SharedPreferences.getInstance()).getString(key), isNull);
    expect(
      await const FlutterSecureStorage().read(key: key),
      'connect.sid=old',
    );
    expect(await store.read(), 'connect.sid=old');
  });

  test('write keeps the cookie out of plain preferences', () async {
    SharedPreferences.setMockInitialValues({key: 'connect.sid=stale'});
    FlutterSecureStorage.setMockInitialValues({});
    final store = SecureCookieStore();
    await store.write('connect.sid=new');
    expect((await SharedPreferences.getInstance()).getString(key), isNull);
    expect(await store.read(), 'connect.sid=new');
    await store.clear();
    expect(await store.read(), isNull);
  });

  test('secure cookie wins over a leftover plain copy', () async {
    SharedPreferences.setMockInitialValues({key: 'connect.sid=plain'});
    FlutterSecureStorage.setMockInitialValues({key: 'connect.sid=secure'});
    expect(await SecureCookieStore().read(), 'connect.sid=secure');
  });
}
