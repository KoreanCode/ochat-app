import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ochat_app/core/api/ochat_api.dart';
import 'package:ochat_app/core/models/ochat_models.dart';
import 'package:ochat_app/core/session/ochat_session.dart';
import 'package:ochat_app/features/chat/presentation/channel_settings_view_model.dart';
import 'package:ochat_app/features/chat/presentation/search_view_model.dart';
import 'package:ochat_app/features/files/domain/share_models.dart';
import 'package:ochat_app/features/files/presentation/files_view_model.dart';
import 'package:ochat_app/features/files/presentation/share_view_model.dart';
import 'package:ochat_app/features/home/presentation/home_dashboard_view_model.dart';
import 'package:ochat_app/features/schedule/presentation/schedule_view_model.dart';
import 'package:ochat_app/features/settings/domain/notification_preferences.dart';
import 'package:ochat_app/features/settings/presentation/settings_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef Call = ({String path, String method, Map<String, dynamic>? body});

class FakeApi extends OchatApi {
  final calls = <Call>[];
  final failing = <String>{};
  List<OchatSchedule> schedules = [];
  ({String current, String next})? passwordChange;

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
      'members': [
        {'username': 'me', 'displayName': '나', 'role': 'owner'},
        {'username': 'kim', 'displayName': '김대리', 'role': 'member'},
      ],
      'mutedChannelIds': ['team'],
      'users': [
        {'username': 'kim', 'displayName': '김대리'},
        {'username': 'lee', 'displayName': '이과장'},
      ],
      'messages': [
        {
          'id': 'm1',
          'channelId': 'team',
          'authorUsername': 'kim',
          'authorDisplayName': '김대리',
          'content': '회의록',
          'createdAt': '2026-12-04T00:00:00.000Z',
        },
      ],
      'mode': 'restricted',
      'canManage': true,
      'canOwn': false,
      'direct': [],
      'inherited': [],
      'rootFolders': [
        {'id': 'f1', 'name': '공용'},
      ],
      'rootFiles': [
        {'id': 'a', 'filename': 'a.txt', 'size': 1, 'uploadedByUsername': 'me'},
        {'id': 'b', 'filename': 'b.txt', 'size': 1, 'source': 'chat'},
      ],
      'folders': [
        {
          'id': 'f1',
          'name': '공용',
          'children': [
            {'id': 'f2', 'name': '하위'},
          ],
        },
      ],
    };
  }

  @override
  Future<List<OchatSchedule>> mySchedules(String serverUrl) async {
    if (failing.contains('schedules')) throw const ApiException('일정 오류');
    return [...schedules];
  }

  @override
  Future<OchatDashboardSummary> dashboardSummary(String serverUrl) async =>
      const OchatDashboardSummary(
        activeTodoCount: 2,
        todos: [],
        recentMessages: [],
      );

  @override
  Future<void> changePassword(
    String serverUrl, {
    required String currentPassword,
    required String newPassword,
  }) async => passwordChange = (current: currentPassword, next: newPassword);
}

OchatSession sessionFor(FakeApi api, {String role = 'user'}) =>
    OchatSession(api: api)
      ..serverUrl = 'http://localhost'
      ..user = OchatUser(username: 'me', displayName: '나', role: role);

Future<void> settle() async {
  for (var i = 0; i < 4; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

OchatSchedule schedule(String id, DateTime start, [DateTime? end]) =>
    OchatSchedule(
      id: id,
      content: id,
      scheduledAt: start,
      endAt: end,
      channelId: 'team',
      createdBy: 'kim',
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  /// Provider를 살려 두고 첫 로딩이 끝난 뒤의 notifier를 돌려준다.
  Future<N> open<N extends AutoDisposeFamilyNotifier<S, A>, S, A>(
    AutoDisposeFamilyNotifierProvider<N, S, A> provider,
    OchatSession session,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    addTearDown(session.dispose);
    final sub = container.listen(provider, (_, _) {});
    addTearDown(sub.close);
    await settle();
    return container.read(provider.notifier);
  }

  test('channel settings loads members and reloads after a change', () async {
    final api = FakeApi();
    final session = sessionFor(api);
    final model = await open(
      channelSettingsViewModelProvider((
        session: session,
        channelId: 'team',
        isPrivate: true,
      )),
      session,
    );
    expect(model.state.members.length, 2);
    expect(model.state.muted, isTrue);
    expect(model.isOwner, isTrue);
    expect((await model.inviteCandidates())!.single.username, 'lee');

    api.calls.clear();
    expect(await model.toggleMuted(), isTrue);
    expect(api.calls.first.method, 'DELETE');
    expect(api.calls.first.path, '/api/notification-mutes/team');
    expect(api.calls.any((c) => c.path.endsWith('/members')), isTrue);
    expect(model.state.busy, isFalse);
  });

  test('channel settings reports a failed change once', () async {
    final api = FakeApi();
    final session = sessionFor(api);
    final model = await open(
      channelSettingsViewModelProvider((
        session: session,
        channelId: 'team',
        isPrivate: false,
      )),
      session,
    );
    expect(model.state.members, isEmpty);
    api.failing.add('/api/channels/team/rename');
    expect(await model.rename('새 이름'), isFalse);
    expect(model.state.error, '권한이 없습니다.');
    model.clearError();
    expect(model.state.error, isNull);
  });

  test('search limits to the current channel only when asked', () async {
    final api = FakeApi();
    final session = sessionFor(api);
    final model = await open(searchViewModelProvider(session), session);
    await model.search('  ', currentChannelId: 'team');
    expect(api.calls, isEmpty);

    await model.search('회의', currentChannelId: 'team');
    expect(api.calls.single.path, isNot(contains('channelId')));
    expect(model.state.items.single.content, '회의록');

    model.setChannelOnly(true);
    await model.search('회의', currentChannelId: 'team');
    expect(api.calls.last.path, contains('channelId=team'));
    expect(model.state.busy, isFalse);
  });

  test('share settings load, change and reload', () async {
    final api = FakeApi();
    final session = sessionFor(api);
    final model = await open(
      shareViewModelProvider((session: session, type: 'folder', id: 'f1')),
      session,
    );
    expect(model.state.settings!.mode, 'restricted');
    expect(model.state.canManage, isTrue);
    expect(model.state.canOwn, isFalse);

    api.calls.clear();
    await model.setUserRole('kim', 'editor');
    expect(
      api.calls.first.path,
      '/api/drive/items/folder/f1/permissions/user/kim',
    );
    expect(api.calls.first.body, {'role': 'editor'});
    expect(api.calls.last.path, '/api/drive/items/folder/f1/permissions');
  });

  test('share permission falls back to everyone when the name is blank', () {
    SharePermission of(Map<String, dynamic> json) =>
        SharePermission.fromJson(json);
    expect(
      of({'principalType': 'everyone', 'principalId': ''}).label,
      '모든 사용자',
    );
    expect(of({'principalType': 'user', 'principalId': 'kim'}).label, 'kim');
    expect(
      of({
        'principalType': 'user',
        'principalId': 'kim',
        'displayName': '김',
      }).label,
      '김',
    );
  });

  test('share settings mark a failed first load for retry', () async {
    final api = FakeApi()..failing.add('/api/drive/items');
    final session = sessionFor(api);
    final model = await open(
      shareViewModelProvider((session: session, type: 'file', id: 'a')),
      session,
    );
    expect(model.state.settings, isNull);
    expect(model.state.loadFailed, isTrue);
    api.failing.clear();
    await model.load();
    expect(model.state.loadFailed, isFalse);
    expect(model.state.settings, isNotNull);
  });

  test('files selection, delete rule and bulk actions', () async {
    final api = FakeApi();
    final session = sessionFor(api);
    final model = await open(
      filesViewModelProvider((session: session, folderId: null)),
      session,
    );
    expect(model.state.loading, isFalse);
    expect(model.state.folders.single.name, '공용');
    final mine = model.state.files.first, chatFile = model.state.files.last;
    expect(model.canDelete(mine), isTrue);
    expect(model.canDelete(chatFile), isFalse);

    model
      ..toggleFile('a')
      ..toggleFolder('f1')
      ..toggleFile('b')
      ..toggleFile('b');
    expect(model.state.selectedCount, 2);
    expect(
      (await model.moveTargets(model.state.selectedFolders))!.map((f) => f.id),
      ['f2'],
    );

    api.calls.clear();
    await model.moveSelected(null);
    expect(api.calls.first.path, '/api/drive/items/move');
    expect(api.calls.first.body, {
      'fileIds': ['a'],
      'folderIds': ['f1'],
      'targetFolderId': null,
    });
    expect(model.state.selectedCount, 0);
  });

  test('files keep the selection when a bulk action fails', () async {
    final api = FakeApi();
    final session = sessionFor(api);
    final model = await open(
      filesViewModelProvider((session: session, folderId: 'f1')),
      session,
    );
    model.toggleFile('a');
    api.failing.add('/api/drive/items/delete');
    await model.trashSelected();
    expect(model.state.selectedFiles, {'a'});
    expect(model.state.error, '권한이 없습니다.');
  });

  test('schedule steps by the view unit and finds overlapping days', () async {
    final day = DateTime(2026, 12, 4);
    final api = FakeApi()
      ..schedules = [
        schedule(
          'late',
          day.add(const Duration(hours: 23)),
          day.add(const Duration(hours: 25)),
        ),
        schedule('early', day.add(const Duration(hours: 9))),
      ];
    final session = sessionFor(api);
    final model = await open(scheduleViewModelProvider(session), session);
    expect(model.state.items.map((i) => i.id), ['early', 'late']);
    expect(model.state.startingOn(day).length, 2);
    final next = day.add(const Duration(days: 1));
    expect(model.state.startingOn(next), isEmpty);
    expect(model.state.overlapping(next).single.id, 'late');
    expect(model.canEdit(model.state.items.first), isFalse);

    model.select(day);
    model.step(1);
    expect(model.state.selected, next);
    model.setMode(ScheduleMode.week);
    model.step(-1);
    expect(model.state.selected, day.subtract(const Duration(days: 6)));
    model.setMode(ScheduleMode.month);
    model.step(1);
    expect(model.state.selected, DateTime(2026, 12, 1));
    model.openDay(day);
    expect(model.state.mode, ScheduleMode.day);
  });

  test('master can edit any schedule', () async {
    final api = FakeApi()..schedules = [schedule('a', DateTime(2026, 12, 4))];
    final session = sessionFor(api, role: 'master');
    final model = await open(scheduleViewModelProvider(session), session);
    expect(model.canEdit(model.state.items.single), isTrue);
  });

  test('home keeps the summary when schedules fail', () async {
    final now = DateTime.now();
    final api = FakeApi()
      ..schedules = [
        schedule('past', now.subtract(const Duration(days: 2))),
        schedule('today', DateTime(now.year, now.month, now.day, 12)),
        schedule('later', now.add(const Duration(days: 3))),
      ];
    final session = sessionFor(api);
    final model = await open(homeDashboardViewModelProvider(session), session);
    expect(model.state.loading, isFalse);
    expect(model.state.summary!.activeTodoCount, 2);
    expect(model.state.schedules.map((i) => i.id), ['today', 'later']);
    expect(model.state.todaySchedules.single.id, 'today');

    api.failing.add('schedules');
    await model.load();
    expect(model.state.error, '일정 오류');
    expect(model.state.summary, isNotNull);
    expect(model.state.schedules.length, 2);
  });

  test('settings store notification flags on this device', () async {
    SharedPreferences.setMockInitialValues({
      'settings.notifications.channel': true,
      'settings.notifications.start': '08:30',
    });
    final session = sessionFor(FakeApi());
    final model = await open(settingsViewModelProvider(session), session);
    expect(model.state.loading, isFalse);
    expect(model.state.notifications[NotificationFlag.channelMessages], isTrue);
    expect(model.state.notifications[NotificationFlag.sound], isTrue);
    expect(model.state.notifications.start, '08:30');

    await model.setFlag(NotificationFlag.sound, false);
    await model.setHours(end: '20:00');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('settings.notifications.sound'), isFalse);
    expect(prefs.getString('settings.notifications.end'), '20:00');
    expect(model.state.notifications.end, '20:00');
    expect(model.state.notifications.start, '08:30');
  });

  test('settings validate a new password before calling the server', () async {
    final api = FakeApi();
    final session = sessionFor(api);
    final model = await open(settingsViewModelProvider(session), session);
    expect(
      await model.changePassword(
        current: 'a',
        next: 'short1',
        confirm: 'short1',
      ),
      contains('8자 이상'),
    );
    expect(
      await model.changePassword(
        current: 'a',
        next: 'password1',
        confirm: 'password2',
      ),
      contains('일치하지'),
    );
    expect(api.passwordChange, isNull);
    expect(
      await model.changePassword(
        current: 'old',
        next: 'password1',
        confirm: 'password1',
      ),
      isNull,
    );
    expect(api.passwordChange, (current: 'old', next: 'password1'));
    expect(model.state.notice!.isError, isFalse);
  });

  test('settings reject an empty display name and a large avatar', () async {
    final session = sessionFor(FakeApi());
    final model = await open(settingsViewModelProvider(session), session);
    await model.saveDisplayName('   ');
    expect(model.state.notice!.isError, isTrue);
    model.clearNotice();
    await model.saveAvatar(
      List.filled(SettingsViewModel.maxAvatarBytes + 1, 0),
      'png',
    );
    expect(model.state.notice!.text, contains('5MB'));
    expect(model.state.saving, isFalse);
  });
}
