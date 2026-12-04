import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ochat_app/core/api/ochat_api.dart';
import 'package:ochat_app/core/models/ochat_models.dart';
import 'package:ochat_app/core/session/ochat_session.dart';
import 'package:ochat_app/features/settings/presentation/admin_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AdminApi extends OchatApi {
  final calls = <({String path, String method, Map<String, dynamic>? body})>[];
  final failing = <String>{};

  @override
  Future<Map<String, dynamic>> request(
    String serverUrl,
    String path, {
    String method = 'GET',
    Map<String, dynamic>? body,
  }) async {
    calls.add((path: path, method: method, body: body));
    if (failing.any(path.startsWith)) throw const ApiException('권한이 없습니다.');
    return {
      'success': true,
      'users': [
        {'username': 'kim', 'displayName': '김대리', 'role': 'user'},
      ],
      'logs': [
        {
          'id': 'l1',
          'action': 'user.create',
          'actorUsername': 'me',
          'actorDisplayName': '나',
          'targetId': 'kim',
          'createdAt': '2026-12-04T00:00:00.000Z',
        },
      ],
      'channels': [
        {'id': 'team', 'name': '팀'},
      ],
      'storage': {
        'usage': {'chatBytes': 1048576, 'driveBytes': 2097152},
        'actualHostBytes': 4194304,
        'availableDiskBytes': null,
      },
      'available': true,
      'provider': 'claude',
      'code': '',
    };
  }
}

OchatSession sessionFor(AdminApi api) => OchatSession(api: api)
  ..serverUrl = 'http://localhost'
  ..user = const OchatUser(username: 'me', displayName: '나', role: 'master');

Future<void> settle() => Future<void>.delayed(Duration.zero);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('admin loads typed data and reloads after a change', () async {
    final api = AdminApi();
    final session = sessionFor(api);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    addTearDown(session.dispose);
    final provider = adminViewModelProvider(session);
    final sub = container.listen(provider, (_, _) {});
    addTearDown(sub.close);
    await settle();
    await settle();
    final state = container.read(provider);
    expect(state.busy, isFalse);
    expect(state.users.single.displayName, '김대리');
    expect(state.logs.single.actorLabel, '나');
    expect(state.channels.single.id, 'team');
    expect(state.storage.driveBytes, 2097152);
    expect(state.storage.availableDiskBytes, isNull);

    final model = container.read(provider.notifier);
    api.calls.clear();
    await model.changeRole(state.users.single, 'sub-master');
    expect(api.calls.first.path, '/api/admin/users/kim/role');
    expect(api.calls.first.body, {'role': 'sub-master'});
    expect(api.calls.map((c) => c.path), contains('/api/admin/users'));

    await model.selectStorageUser('kim');
    expect(api.calls.last.path, '/api/admin/storage?username=kim');
  });

  test('failed admin change reports error and stays usable', () async {
    final api = AdminApi();
    final session = sessionFor(api);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    addTearDown(session.dispose);
    final provider = adminViewModelProvider(session);
    final sub = container.listen(provider, (_, _) {});
    addTearDown(sub.close);
    await settle();
    await settle();
    api.failing.add('/api/admin/kick');
    final model = container.read(provider.notifier);
    await model.kick(container.read(provider).users.single);
    expect(container.read(provider).error, '권한이 없습니다.');
    expect(container.read(provider).busy, isFalse);
    expect(container.read(provider).users, hasLength(1));
  });

  test('server status keeps checking when one item fails', () async {
    final api = AdminApi()..failing.add('/api/health');
    final session = sessionFor(api);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    addTearDown(session.dispose);
    final provider = serverStatusViewModelProvider(session);
    final sub = container.listen(provider, (_, _) {});
    addTearDown(sub.close);
    await settle();
    await settle();
    final checks = {
      for (final c in container.read(provider).checks) c.label: c.status,
    };
    expect(checks, {
      '서버 연결': '확인 불가',
      'AI 비서': 'claude 사용 가능',
      '서버 코드': '사용하지 않음',
      '알림 공개키': '정상',
    });
  });
}
