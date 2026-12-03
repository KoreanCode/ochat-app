import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ochat_app/core/api/ochat_api.dart';
import 'package:ochat_app/core/models/ochat_models.dart';
import 'package:ochat_app/core/session/ochat_session.dart';

class SessionApi extends OchatApi {
  Object? error;
  Completer<OchatUser>? pending;
  int cancelled = 0;
  @override
  Future<OchatUser> currentUser(String url) async {
    if (error != null) throw error!;
    return pending?.future ?? const OchatUser(username: 'me', displayName: '나');
  }

  @override
  void cancelPendingRequests() {
    cancelled++;
    super.cancelPendingRequests();
  }

  @override
  Future<void> logout(String url) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(
    () => SharedPreferences.setMockInitialValues({
      'ochat.serverUrl': 'https://example.com',
      'ochat.sessionCookie': 'connect.sid=old',
    }),
  );

  test('offline restore retains authentication and retry recovers', () async {
    final api = SessionApi()..error = const ApiConnectionException();
    final session = OchatSession(api: api);
    addTearDown(session.dispose);
    await session.restore();
    expect(session.phase, SessionPhase.unavailable);
    expect(api.cookie, 'connect.sid=old');
    expect(session.serverUnavailable, true);
    api.error = null;
    expect(await session.retryServerConnection(), true);
    expect(session.phase, SessionPhase.ready);
    expect(session.serverUnavailable, false);
  });

  test('saved text scale is limited to the supported settings range', () async {
    SharedPreferences.setMockInitialValues({'settings.appearance.scale': 5.0});
    final session = OchatSession();
    addTearDown(session.dispose);
    await session.restore();
    expect(session.textScale, 1.3);
    await session.setAppearance(scale: 4.0);
    expect(session.textScale, 1.3);
    expect(
      (await SharedPreferences.getInstance()).getDouble(
        'settings.appearance.scale',
      ),
      1.3,
    );
  });

  test('expired session goes to login and removes stored cookie', () async {
    final api = SessionApi()..error = ApiUnauthorizedException();
    final session = OchatSession(api: api);
    addTearDown(session.dispose);
    await session.restore();
    expect(session.phase, SessionPhase.login);
    expect(api.cookie, isNull);
    expect(
      (await SharedPreferences.getInstance()).getString('ochat.sessionCookie'),
      isNull,
    );
  });

  test('late restore cannot reopen a session after logout', () async {
    final api = SessionApi()..pending = Completer();
    final session = OchatSession(api: api);
    addTearDown(session.dispose);
    final restore = session.restore();
    await Future<void>.delayed(Duration.zero);
    await session.logout();
    api.pending!.complete(const OchatUser(username: 'old', displayName: '이전'));
    await restore;
    expect(session.phase, SessionPhase.login);
    expect(session.user, isNull);
    expect(api.cookie, isNull);
    expect(api.cancelled, 1);
  });

  test('changing server clears old identity and credentials', () async {
    final api = SessionApi();
    final session = OchatSession(api: api);
    addTearDown(session.dispose);
    await session.restore();
    final before = session.revision;
    await session.saveServer('https://new.example.com');
    expect(session.revision, greaterThan(before));
    expect(session.serverUrl, 'https://new.example.com');
    expect(session.user, isNull);
    expect(api.cookie, isNull);
    expect(session.phase, SessionPhase.login);
  });
}
