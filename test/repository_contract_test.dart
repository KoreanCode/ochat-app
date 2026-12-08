import 'package:flutter_test/flutter_test.dart';
import 'package:ochat_app/core/api/ochat_api.dart';
import 'package:ochat_app/core/data/user_repository.dart';
import 'package:ochat_app/core/session/ochat_session.dart';
import 'package:ochat_app/core/session/session_api.dart';
import 'package:ochat_app/core/models/ochat_models.dart';
import 'package:ochat_app/features/chat/data/channel_repository.dart';
import 'package:ochat_app/features/chat/data/message_repository.dart';
import 'package:ochat_app/features/files/data/share_repository.dart';
import 'support/fake_chat_api.dart';

typedef Call = ({String path, String method, Map<String, dynamic>? body});

/// 경로별 응답을 정해 두고 호출 내역을 기록한다.
class RecordingApi extends OchatApi {
  RecordingApi(this.responses);
  final Map<String, Map<String, dynamic>> responses;
  final calls = <Call>[];

  @override
  Future<Map<String, dynamic>> request(
    String serverUrl,
    String path, {
    String method = 'GET',
    Map<String, dynamic>? body,
  }) async {
    calls.add((path: path, method: method, body: body));
    return responses[path] ?? {'success': true};
  }
}

SessionApi apiFor(RecordingApi api) =>
    SessionApi(OchatSession(api: api)..serverUrl = 'http://localhost');

void main() {
  test('request without server address fails before sending', () {
    final api = RecordingApi({});
    expect(
      () => SessionApi(OchatSession(api: api)).get('/api/users'),
      throwsA(isA<ApiException>()),
    );
    expect(api.calls, isEmpty);
  });

  test('channel repository maps members, mutes and encodes paths', () async {
    final api = RecordingApi({
      '/api/channels/a%2Fb/members': {
        'members': [
          {'username': 'me', 'displayName': '나', 'role': 'owner'},
          {'username': 'kim'},
        ],
      },
      '/api/notification-mutes': {
        'mutedChannelIds': ['a/b'],
      },
    });
    final repository = ChannelRepository(apiFor(api));
    final members = await repository.members('a/b');
    expect(members.first.isOwner, isTrue);
    expect(members.last.label, 'kim');
    expect(members.last.isOwner, isFalse);
    expect(await repository.isMuted('a/b'), isTrue);
    expect(await repository.isMuted('other'), isFalse);

    api.calls.clear();
    await repository.setMuted('a/b', true);
    await repository.setMuted('a/b', false);
    await repository.search('회의 자료', channelId: 'a/b');
    expect(api.calls.map((c) => '${c.method} ${c.path}'), [
      'PUT /api/notification-mutes/a%2Fb',
      'DELETE /api/notification-mutes/a%2Fb',
      'GET /api/messages/search?q=%ED%9A%8C%EC%9D%98+%EC%9E%90%EB%A3%8C&limit=100&channelId=a%2Fb',
    ]);
  });

  test('share repository maps settings and sends role changes', () async {
    final api = RecordingApi({
      '/api/drive/items/folder/f1/permissions': {
        'mode': 'restricted',
        'canManage': true,
        'direct': [
          {'principalType': 'user', 'principalId': 'kim', 'role': 'editor'},
          {'principalType': 'everyone', 'role': 'viewer'},
        ],
        'inherited': [],
      },
    });
    final repository = ShareRepository(apiFor(api), type: 'folder', id: 'f1');
    final settings = await repository.load();
    expect(settings.mode, 'restricted');
    expect(settings.canManage, isTrue);
    expect(settings.canOwn, isFalse);
    expect(settings.direct.first.isUser, isTrue);
    expect(settings.direct.last.label, '모든 사용자');

    await repository.setUserRole('kim', 'viewer');
    await repository.transferOwner('kim');
    final sent = api.calls.skip(1).toList();
    expect(sent.map((c) => '${c.method} ${c.path}'), [
      'PUT /api/drive/items/folder/f1/permissions/user/kim',
      'POST /api/drive/items/folder/f1/transfer-owner',
    ]);
    expect(sent.first.body, {'role': 'viewer'});
    expect(sent.last.body, {'username': 'kim'});
  });

  test('people list excludes the AI assistant account', () async {
    final api = RecordingApi({
      '/api/users': {
        'users': [
          {'username': 'kim', 'displayName': '김대리'},
          {'username': 'ai-assistant', 'displayName': 'AI 비서'},
        ],
      },
    });
    final people = await UserRepository(apiFor(api)).people();
    expect(people.map((u) => u.username), ['kim']);
  });

  test('chat repositories forward to the session api', () async {
    final api = FakeChatApi()
      ..channelList = const [OchatChannel(id: 'a', name: 'a')]
      ..unread = {'a': 2};
    final session = OchatSession(api: api)..serverUrl = 'https://test.invalid';
    final channels = ChannelRepository(SessionApi(session));
    final messages = MessageRepository(SessionApi(session));
    expect((await channels.channels()).single.id, 'a');
    expect(await channels.unreadCounts(), {'a': 2});
    await channels.reorder(['b', 'a']);
    expect(api.orders.single, ['b', 'a']);
    await messages.markRead('a', 'm1');
    expect(api.reads, ['m1']);
    session.dispose();
  });
}
