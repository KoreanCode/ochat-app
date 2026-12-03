import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:ochat_app/core/api/ochat_api.dart';
import 'package:ochat_app/core/models/ochat_models.dart';
import 'package:ochat_app/core/session/ochat_session.dart';
import 'package:ochat_app/features/chat/chat_controller.dart';

OchatMessage message(String id) => OchatMessage(
  id: id,
  channelId: 'room',
  authorUsername: 'other',
  authorDisplayName: '상대',
  content: id,
  createdAt: DateTime.utc(2026, 1, 1),
);

class ChatApi extends OchatApi {
  final reads = <String>[];
  bool failRead = false;
  Completer<Map<String, dynamic>>? page;
  @override
  Future<void> markChannelRead(String url, String channel, String id) async {
    if (failRead) throw const ApiException('실패');
    reads.add(id);
  }

  @override
  Future<Map<String, int>> unreadChannelCounts(String url) async => {'room': 3};
  @override
  Future<Map<String, dynamic>> request(
    String url,
    String path, {
    String method = 'GET',
    Map<String, dynamic>? body,
  }) async =>
      page?.future ??
      {
        'messages': [
          {
            'id': 'new',
            'channelId': 'room',
            'content': 'new',
            'createdAt': '2026-01-01T01:00:00Z',
          },
        ],
        'hasMore': false,
      };
}

class ConnectedChat extends ChatController {
  ConnectedChat(super.session);
  @override
  bool get connected => true;
}

void main() {
  testWidgets('send timeout is retryable with same id and reply reference', (
    tester,
  ) async {
    final api = ChatApi();
    final session = OchatSession(api: api)
      ..serverUrl = 'https://test.invalid'
      ..user = const OchatUser(username: 'me', displayName: '나');
    final chat = ConnectedChat(session)
      ..selectedChannel = const OchatChannel(id: 'room', name: '일반')
      ..replyingTo = message('original');
    expect(chat.send('test'), true);
    final original = chat.messages.single;
    await tester.pump(const Duration(seconds: 16));
    final failed = chat.messages.firstWhere((m) => m.id == original.id);
    expect(failed.sendFailed, true);
    expect(chat.retryMessage(failed), true);
    final retry = chat.messages.firstWhere((m) => m.id == original.id);
    expect(retry.clientTempId, original.clientTempId);
    expect(retry.parentMessageId, 'original');
    expect(retry.isPending, true);
    chat.dispose();
    session.dispose();
  });
  testWidgets('server confirmation removes optimistic message and timeout', (
    tester,
  ) async {
    final api = ChatApi()..page = Completer();
    final session = OchatSession(api: api)
      ..serverUrl = 'https://test.invalid'
      ..user = const OchatUser(username: 'me', displayName: '나');
    final chat = ConnectedChat(session)
      ..selectedChannel = const OchatChannel(id: 'room', name: '일반')
      ..messages = [message('last')];
    chat.send('test');
    final pending = chat.messages.last;
    await tester.pump(const Duration(milliseconds: 700));
    api.page!.complete({
      'messages': [
        {
          'id': 'confirmed',
          'channelId': 'room',
          'clientTempId': pending.clientTempId,
          'content': 'test',
          'createdAt': '2026-01-01T01:00:00Z',
        },
      ],
      'hasMore': false,
    });
    await tester.pump();
    await tester.pump(const Duration(seconds: 16));
    expect(
      chat.messages.where((m) => m.clientTempId == pending.clientTempId).length,
      1,
    );
    expect(chat.messages.last.id, 'confirmed');
    expect(chat.messages.last.sendFailed, false);
    chat.dispose();
    session.dispose();
  });
  TestWidgetsFlutterBinding.ensureInitialized();
  late ChatApi api;
  late OchatSession session;
  late ChatController chat;
  setUp(() {
    api = ChatApi();
    session = OchatSession(api: api)..serverUrl = 'https://test.invalid';
    chat = ChatController(session)
      ..selectedChannel = const OchatChannel(id: 'room', name: '일반')
      ..messages = [message('last')]
      ..unreadChannelCounts = {'room': 3};
  });
  tearDown(() {
    chat.dispose();
    session.dispose();
  });

  test('not at latest does not mark read; latest marks only once', () async {
    await chat.markVisibleMessagesRead();
    expect(api.reads, isEmpty);
    chat.setViewportAtLatest(true);
    await Future<void>.delayed(Duration.zero);
    expect(api.reads, ['last']);
    await chat.markVisibleMessagesRead();
    expect(api.reads, ['last']);
    expect(chat.unreadChannelCounts, isEmpty);
  });
  test('background and failed writes preserve unread', () async {
    chat.setAppActive(false);
    chat.setViewportAtLatest(true);
    await chat.markVisibleMessagesRead();
    expect(api.reads, isEmpty);
    api.failRead = true;
    chat.setAppActive(true);
    await Future<void>.delayed(Duration.zero);
    expect(chat.unreadChannelCounts['room'], 3);
  });
  test('sync merges missed messages without duplicates', () async {
    await chat.synchronizeMessages();
    await chat.synchronizeMessages();
    expect(chat.messages.map((m) => m.id), ['last', 'new']);
  });
  test('reply reference survives decoding and profile copy', () {
    final reply = OchatMessage.fromJson({
      'id': 'reply',
      'parentMessageId': 'original',
      'type': 'user',
    }).copyWith(authorAvatar: '/avatar');
    expect(reply.parentMessageId, 'original');
  });
  test('removing draft attachment does not send or change messages', () {
    final file = OchatAttachment.fromJson({'id': 'file', 'filename': 'a.pdf'});
    chat.draftAttachments = [file];
    chat.removeDraftAttachment(file);
    expect(chat.draftAttachments, isEmpty);
    expect(chat.messages.single.id, 'last');
  });
  test('late sync cannot contaminate a different channel', () async {
    api.page = Completer();
    final sync = chat.synchronizeMessages();
    chat.showChannelList();
    api.page!.complete({
      'messages': [
        {'id': 'late'},
      ],
      'hasMore': false,
    });
    await sync;
    expect(chat.messages, isEmpty);
  });
}
