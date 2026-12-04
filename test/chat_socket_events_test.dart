import 'package:flutter_test/flutter_test.dart';
import 'package:ochat_app/core/api/ochat_api.dart';
import 'package:ochat_app/core/models/ochat_models.dart';
import 'package:ochat_app/core/session/ochat_session.dart';
import 'package:ochat_app/features/chat/chat_controller.dart';

class EventApi extends OchatApi {
  int directLoads = 0;
  @override
  Future<List<OchatDmChannel>> directChannels(String url) async {
    directLoads++;
    return const [
      OchatDmChannel(id: 'dm1', otherUsername: 'kim', otherDisplayName: '김대리'),
    ];
  }

  @override
  Future<Map<String, int>> unreadChannelCounts(String url) async => {};
}

class _OrderApi extends OchatApi {
  _OrderApi(this.sent);
  final List<List<dynamic>> sent;
  @override
  Future<Map<String, dynamic>> request(
    String serverUrl,
    String path, {
    String method = 'GET',
    Map<String, dynamic>? body,
  }) async {
    if (path == '/api/channels/order') sent.add(body!['orderedIds'] as List);
    return {'success': true};
  }
}

OchatMessage message(String id, String channelId) => OchatMessage(
  id: id,
  channelId: channelId,
  authorUsername: 'kim',
  authorDisplayName: '김대리',
  content: id,
  createdAt: DateTime.utc(2026, 1, 1),
);

void main() {
  late EventApi api;
  late OchatSession session;
  late ChatController chat;
  setUp(() {
    api = EventApi();
    session = OchatSession(api: api)..serverUrl = 'https://test.invalid';
    chat = ChatController(session)
      ..selectedChannel = const OchatChannel(id: 'room', name: '일반');
  });
  tearDown(() {
    chat.dispose();
    session.dispose();
  });

  test('dm-opened refreshes the direct channel list', () async {
    chat.onDmOpened();
    await Future<void>.delayed(Duration.zero);
    expect(api.directLoads, 1);
    expect(chat.directChannels.single.otherDisplayName, '김대리');
  });

  test('schedule alert is forwarded to the registered handler', () {
    final received = <OchatSchedule>[];
    chat.onScheduleAlertReceived = received.add;
    chat.onScheduleAlert(
      OchatSchedule.fromJson({
        'id': 's1',
        'content': '주간 회의',
        'scheduledAt': '2026-12-04T01:00:00.000Z',
        'channelId': 'room',
      }),
    );
    expect(received.single.content, '주간 회의');
    expect(received.single.channelId, 'room');
  });

  test(
    'reorder uses the index after removal and sends the new order',
    () async {
      final sent = <List<dynamic>>[];
      final orderApi = _OrderApi(sent);
      final orderSession = OchatSession(api: orderApi)
        ..serverUrl = 'https://test.invalid';
      final controller = ChatController(orderSession)
        ..channels = const [
          OchatChannel(id: 'a', name: 'a'),
          OchatChannel(id: 'b', name: 'b'),
          OchatChannel(id: 'c', name: 'c'),
        ];
      // 첫 항목을 맨 끝으로: 뺀 뒤 목록(b, c)에서 위치 2.
      await controller.reorderChannels(0, 2);
      expect(controller.channels.map((c) => c.id), ['b', 'c', 'a']);
      await controller.reorderChannels(2, 0);
      expect(controller.channels.map((c) => c.id), ['a', 'b', 'c']);
      expect(sent.last, ['a', 'b', 'c']);
      controller.dispose();
      orderSession.dispose();
    },
  );

  test('messages for other channels are not added to the open channel', () {
    chat.onNewMessage(message('here', 'room'));
    chat.onNewMessage(message('elsewhere', 'other'));
    chat.onMessageChanged(message('elsewhere', 'other'));
    expect(chat.messages.map((m) => m.id), ['here']);
  });

  test('ai stream chunks build up one message and end clears busy', () {
    chat.onAiStreamStarted('room', 'ai1');
    expect(chat.aiBusy, isTrue);
    chat.onAiStreamChunk('ai1', '안녕');
    chat.onAiStreamChunk('ai1', '하세요');
    expect(chat.messages.single.content, '안녕하세요');
    chat.onAiStreamEnded('ai1', '안녕하세요.');
    expect(chat.messages.single.content, '안녕하세요.');
    expect(chat.aiBusy, isFalse);

    chat.onAiStreamStarted('other', 'ai2');
    expect(chat.messages, hasLength(1));
  });
}
