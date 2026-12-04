import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ochat_app/core/api/ochat_api.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ochat_app/core/models/ochat_models.dart';
import 'package:ochat_app/core/session/ochat_session.dart';
import 'package:ochat_app/features/activity/attendance_page.dart';
import 'package:ochat_app/features/activity/notifications_page.dart';
import 'package:ochat_app/features/activity/presentation/attendance_view_model.dart';
import 'package:ochat_app/features/activity/presentation/notifications_view_model.dart';

typedef Call = ({String path, String method});

class ActivityApi extends OchatApi {
  final calls = <Call>[];
  Object? failure;
  var notifications = <Map<String, dynamic>>[
    {
      'id': 'n1',
      'type': 'mention',
      'title': '멘션',
      'preview': '@me 확인 부탁',
      'channelId': 'team',
      'isRead': false,
    },
    {'id': 'n2', 'type': 'dm', 'title': 'DM', 'preview': '안녕', 'isRead': true},
  ];
  Map<String, dynamic>? today;

  @override
  Future<Map<String, dynamic>> request(
    String serverUrl,
    String path, {
    String method = 'GET',
    Map<String, dynamic>? body,
  }) async {
    calls.add((path: path, method: method));
    if (failure != null) throw failure!;
    if (path.endsWith('/read') && method == 'PATCH') {
      notifications = [
        for (final n in notifications)
          if (path.contains('/${n['id']}/')) {...n, 'isRead': true} else n,
      ];
    }
    if (path == '/api/notifications' && method == 'DELETE') notifications = [];
    if (path == '/api/attendance/clock-in') {
      today = {
        'date': '2026-12-04',
        'username': 'me',
        'clockIn': '2026-12-04T00:00:00.000Z',
      };
    }
    return {
      'success': true,
      'notifications': notifications,
      'record': today,
      'records': [
        {
          'date': '2026-12-01',
          'username': 'kim',
          'displayName': '김대리',
          'clockIn': '2026-12-01T00:01:00.000Z',
          'clockOut': null,
        },
      ],
    };
  }

  @override
  Future<void> logout(String serverUrl) async {}
}

OchatSession sessionFor(ActivityApi api, {String role = 'user'}) =>
    OchatSession(api: api)
      ..serverUrl = 'http://localhost'
      ..user = OchatUser(username: 'me', displayName: '나', role: role);

Future<void> settle() => Future<void>.delayed(Duration.zero);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('notifications load, filter and mutate through repository', () async {
    final api = ActivityApi();
    final session = sessionFor(api);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    addTearDown(session.dispose);
    final provider = notificationsViewModelProvider(session);
    final sub = container.listen(provider, (_, _) {});
    addTearDown(sub.close);
    await settle();
    await settle();
    expect(container.read(provider).loading, isFalse);
    expect(container.read(provider).items, hasLength(2));

    final model = container.read(provider.notifier);
    model.filterBy('unread');
    expect(container.read(provider).visible.single.id, 'n1');
    model.filterBy('dm');
    expect(container.read(provider).visible.single.id, 'n2');

    await model.markRead(container.read(provider).items.first);
    expect(
      api.calls,
      contains((path: '/api/notifications/n1/read', method: 'PATCH')),
    );
    expect(container.read(provider).items.first.isRead, isTrue);

    await model.deleteAll();
    expect(container.read(provider).items, isEmpty);
    expect(container.read(provider).busy, isFalse);
  });

  test('notification failure is exposed once and 401 logs out', () async {
    final api = ActivityApi()..failure = const ApiException('알림 실패');
    final session = sessionFor(api)..phase = SessionPhase.ready;
    final container = ProviderContainer();
    addTearDown(container.dispose);
    addTearDown(session.dispose);
    final provider = notificationsViewModelProvider(session);
    final sub = container.listen(provider, (_, _) {});
    addTearDown(sub.close);
    await settle();
    await settle();
    expect(container.read(provider).error, '알림 실패');
    expect(container.read(provider).loading, isFalse);

    // 주기적 갱신 실패는 조용히 넘어간다.
    container.read(provider.notifier).clearError();
    await container.read(provider.notifier).refresh(silent: true);
    expect(container.read(provider).error, isNull);

    api.failure = ApiUnauthorizedException();
    await container.read(provider.notifier).markAllRead();
    await settle();
    expect(session.phase, SessionPhase.login);
  });

  test('attendance tracks clock state and admin scope', () async {
    final api = ActivityApi();
    final session = sessionFor(api, role: 'master');
    final container = ProviderContainer();
    addTearDown(container.dispose);
    addTearDown(session.dispose);
    final provider = attendanceViewModelProvider(session);
    final sub = container.listen(provider, (_, _) {});
    addTearDown(sub.close);
    await settle();
    await settle();
    final model = container.read(provider.notifier);
    expect(model.isAdmin, isTrue);
    expect(container.read(provider).canClockIn, isTrue);
    expect(container.read(provider).canClockOut, isFalse);
    expect(container.read(provider).records.single.displayName, '김대리');

    await model.clockIn();
    expect(container.read(provider).canClockIn, isFalse);
    expect(container.read(provider).canClockOut, isTrue);

    await model.showEveryone(true);
    expect(api.calls.last.path, startsWith('/api/attendance/all?year='));
    final before = container.read(provider).month;
    await model.shiftMonth(-1);
    final after = container.read(provider).month;
    expect(
      DateTime(before.year, before.month - 1),
      DateTime(after.year, after.month),
    );
  });

  testWidgets('pages render ViewModel data', (tester) async {
    final api = ActivityApi();
    final session = sessionFor(api, role: 'master');
    String? opened;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Navigator(
            onGenerateRoute: (_) => MaterialPageRoute<void>(
              builder: (context) => Scaffold(
                body: Column(
                  children: [
                    TextButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => NotificationsPage(
                            session: session,
                            onOpenChannel: (id) async => opened = id,
                          ),
                        ),
                      ),
                      child: const Text('열기'),
                    ),
                    Expanded(child: AttendancePage(session: session)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('전체 직원 출결'), findsOneWidget);
    expect(find.textContaining('2026-12-01'), findsOneWidget);

    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
    expect(find.text('@me 확인 부탁'), findsOneWidget);
    await tester.tap(find.text('@me 확인 부탁'));
    await tester.pumpAndSettle();
    expect(opened, 'team');
    expect(find.text('알림'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    session.dispose();
  });
}
