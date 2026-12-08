import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:ochat_app/core/api/ochat_api.dart';
import 'package:ochat_app/core/models/ochat_models.dart';
import 'package:ochat_app/features/chat/data/chat_socket.dart';
import 'package:ochat_app/features/chat/presentation/chat_view_model.dart';
import 'support/chat_harness.dart';

OchatMessage message(String id) => OchatMessage(
  id: id,
  channelId: 'room',
  authorUsername: 'other',
  authorDisplayName: '상대',
  content: id,
  createdAt: DateTime.utc(2026, 1, 1),
);

void main() {
  late ChatHarness h;

  setUp(() async {
    h = ChatHarness();
    h.api.unread = {'room': 3};
    await h.directoryVm.refreshUnread();
    h.vm.seed(
      ChatState(
        selectedChannel: const OchatChannel(id: 'room', name: '일반'),
        messages: [message('last')],
      ),
    );
  });
  tearDown(() => h.dispose());

  test('not at latest does not mark read; latest marks only once', () async {
    await h.vm.markVisibleMessagesRead();
    expect(h.api.reads, isEmpty);
    h.vm.setViewportAtLatest(true);
    await Future<void>.delayed(Duration.zero);
    expect(h.api.reads, ['last']);
    await h.vm.markVisibleMessagesRead();
    expect(h.api.reads, ['last']);
    expect(h.directory.unreadCounts, isEmpty);
  });

  test('background and failed writes preserve unread', () async {
    h.vm.setAppActive(false);
    h.vm.setViewportAtLatest(true);
    await h.vm.markVisibleMessagesRead();
    expect(h.api.reads, isEmpty);
    h.api.failRead = true;
    h.vm.setAppActive(true);
    await Future<void>.delayed(Duration.zero);
    expect(h.directory.unreadCounts['room'], 3);
  });

  test('sync merges missed messages without duplicates', () async {
    await h.vm.synchronizeMessages();
    await h.vm.synchronizeMessages();
    expect(h.state.messages.map((m) => m.id), ['last', 'new']);
  });

  test('reply reference survives decoding and profile copy', () {
    final reply = OchatMessage.fromJson({
      'id': 'reply',
      'parentMessageId': 'original',
      'type': 'user',
    }).copyWith(authorAvatar: '/avatar');
    expect(reply.parentMessageId, 'original');
  });

  test('late sync cannot contaminate a different channel', () async {
    h.api.page = Completer();
    final sync = h.vm.synchronizeMessages();
    h.vm.showChannelList();
    h.api.page!.complete({
      'messages': [
        {'id': 'late'},
      ],
      'hasMore': false,
    });
    await sync;
    expect(h.state.messages, isEmpty);
  });

  group('socket events', () {
    // 옮겨 온 테스트의 시작 상태처럼 메시지 없이 채널만 열어 둔다.
    setUp(() {
      h.vm.seed(
        const ChatState(
          selectedChannel: OchatChannel(id: 'room', name: '일반'),
        ),
      );
    });

    test('dm-opened refreshes the direct channel list', () async {
      h.api.directList = const [
        OchatDmChannel(
          id: 'dm1',
          otherUsername: 'kim',
          otherDisplayName: '김대리',
        ),
      ];
      h.vm.onDmOpened();
      await Future<void>.delayed(Duration.zero);
      expect(h.api.directLoads, 1);
      expect(h.directory.directChannels.single.otherDisplayName, '김대리');
    });

    test('schedule alert lands in state', () {
      h.vm.onScheduleAlert(
        OchatSchedule.fromJson({
          'id': 's1',
          'content': '주간 회의',
          'scheduledAt': '2026-12-04T01:00:00.000Z',
          'channelId': 'room',
        }),
      );
      expect(h.state.scheduleAlert?.content, '주간 회의');
      expect(h.state.scheduleAlert?.channelId, 'room');
    });

    test('messages for other channels are not added to the open channel', () {
      final elsewhere = OchatMessage(
        id: 'elsewhere',
        channelId: 'other',
        authorUsername: 'kim',
        authorDisplayName: '김대리',
        content: 'elsewhere',
        createdAt: DateTime.utc(2026, 1, 1),
      );
      h.vm.onNewMessage(message('here'));
      h.vm.onNewMessage(elsewhere);
      h.vm.onMessageChanged(elsewhere);
      expect(h.state.messages.map((m) => m.id), ['here']);
    });

    test('ai stream chunks build up one message and end clears busy', () {
      h.vm.onAiStreamStarted('room', 'ai1');
      expect(h.state.aiBusy, isTrue);
      h.vm.onAiStreamChunk('ai1', '안녕');
      h.vm.onAiStreamChunk('ai1', '하세요');
      expect(h.state.messages.single.content, '안녕하세요');
      h.vm.onAiStreamEnded('ai1', '안녕하세요.');
      expect(h.state.messages.single.content, '안녕하세요.');
      expect(h.state.aiBusy, isFalse);

      h.vm.onAiStreamStarted('other', 'ai2');
      expect(h.state.messages, hasLength(1));
    });
  });

  test('late response after dispose is ignored', () async {
    h.api.page = Completer();
    final pending = h.vm.synchronizeMessages();
    h.container.dispose();
    h.api.page!.complete({
      'messages': [
        {'id': 'late'},
      ],
      'hasMore': false,
    });
    await expectLater(pending, completes);
  });

  test('calls after dispose are ignored', () {
    final vm = h.vm;
    h.container.dispose();
    expect(() {
      vm.setViewportAtLatest(false);
      vm.setAppActive(true);
      vm.showChannelList();
      vm.onNewMessage(message('x'));
    }, returnsNormally);
  });

  test('rebuild resets state and disposes the old socket', () async {
    await h.vm.start();
    final first = h.socket!;
    h.vm.seed(
      h.state.copyWith(
        selectedChannel: const OchatChannel(id: 'room', name: '일반'),
        messages: [message('last')],
      ),
    );
    h.vm.setViewportAtLatest(true);
    await Future<void>.delayed(Duration.zero);
    expect(h.api.reads, ['last']);
    h.container.invalidate(chatViewModelProvider(h.session));
    expect(h.state.selectedChannel, isNull);
    expect(h.state.messages, isEmpty);
    expect(first.disposed, isTrue);
    // 읽음 커서가 남아 있으면 같은 메시지를 다시 읽음 처리하지 않는다.
    h.vm.seed(
      ChatState(
        selectedChannel: const OchatChannel(id: 'room', name: '일반'),
        messages: [message('last')],
      ),
    );
    h.vm.setViewportAtLatest(true);
    await Future<void>.delayed(Duration.zero);
    expect(h.api.reads, ['last', 'last']);
  });

  test(
    'calls started before a rebuild do not write into the new state',
    () async {
      // 새 build가 같은 채널, 같은 진입 번호(0)로 다시 열어 revision과 채널
      // 확인만으로는 이전 요청을 가려낼 수 없는 경우다.
      void reopen() {
        h.container.invalidate(chatViewModelProvider(h.session));
        expect(h.state.messages, isEmpty);
        h.vm.seed(
          ChatState(
            selectedChannel: const OchatChannel(id: 'room', name: '일반'),
            messages: [message('last')],
          ),
        );
      }

      h.api.page = Completer();
      final merged = h.vm.synchronizeMessages();
      reopen();
      h.api.page!.complete({
        'messages': [
          {
            'id': 'late',
            'channelId': 'room',
            'createdAt': '2026-01-01T02:00:00Z',
          },
        ],
        'hasMore': false,
      });
      await merged;
      expect(h.state.messages.map((m) => m.id), ['last']);

      h.api.page = Completer();
      final failed = h.vm.synchronizeMessages();
      reopen();
      h.api.page!.completeError(const ApiException('이전 서버'));
      await failed;
      expect(h.state.error, isNull);
    },
  );

  test(
    'reconnect rejoins the open channel and syncs missed messages',
    () async {
      await h.vm.start();
      h.vm.seed(
        h.state.copyWith(
          selectedChannel: const OchatChannel(id: 'room', name: '일반'),
          messages: [message('last')],
        ),
      );
      h.vm.onSocketConnected();
      await Future<void>.delayed(Duration.zero);
      expect(h.socket!.joined, contains('room'));
      expect(h.state.messages.map((m) => m.id), ['last', 'new']);
    },
  );

  test('directory errors show up as the chat error', () async {
    h.api.unreadError = const ApiException('내부 오류');
    await h.directoryVm.refreshUnread();
    expect(h.state.error, '서버 연결을 확인해주세요.');
  });

  test(
    'entering a channel with unread messages anchors the first unread',
    () async {
      h.vm.showChannelList();
      h.api
        ..unread = {'room': 1}
        ..recentMessages = [
          OchatMessage(
            id: 'old',
            channelId: 'room',
            authorUsername: 'other',
            authorDisplayName: '상대',
            content: 'old',
            createdAt: DateTime.utc(2026, 1, 1),
          ),
          OchatMessage(
            id: 'fresh',
            channelId: 'room',
            authorUsername: 'other',
            authorDisplayName: '상대',
            content: 'fresh',
            createdAt: DateTime.utc(2026, 1, 1, 0, 1),
          ),
        ];
      await h.vm.selectChannel(const OchatChannel(id: 'room', name: '일반'));
      expect(h.state.preparingEntry, isFalse);
      expect(h.state.entryUnreadMessageId, 'fresh');
    },
  );

  // 아래부터 전송 테스트다. 타이머를 쓰는 테스트는 가짜 시간 안에서 만든
  // 하네스를 쓰고, 끝나기 전에 해제해 남은 타이머가 없게 한다. start()는 고른
  // 채널을 지우므로 seed는 그 뒤에 한다.
  testWidgets('send timeout is retryable with same id and reply reference', (
    tester,
  ) async {
    final h = ChatHarness();
    await h.vm.start();
    h.vm.seed(
      h.state.copyWith(
        selectedChannel: const OchatChannel(id: 'room', name: '일반'),
        replyingTo: message('original'),
      ),
    );
    expect(h.vm.send('test'), true);
    final original = h.state.messages.single;
    await tester.pump(const Duration(seconds: 16));
    final failed = h.state.messages.firstWhere((m) => m.id == original.id);
    expect(failed.sendFailed, true);
    expect(h.vm.retryMessage(failed), true);
    final retry = h.state.messages.firstWhere((m) => m.id == original.id);
    expect(retry.clientTempId, original.clientTempId);
    expect(retry.parentMessageId, 'original');
    expect(retry.isPending, true);
    h.dispose();
  });

  testWidgets('server confirmation removes optimistic message and timeout', (
    tester,
  ) async {
    final h = ChatHarness();
    await h.vm.start();
    // 가짜 서버의 채널 목록 조회도 page를 기다리므로 start() 뒤에 건다.
    h.api.page = Completer();
    h.vm.seed(
      h.state.copyWith(
        selectedChannel: const OchatChannel(id: 'room', name: '일반'),
        messages: [message('last')],
      ),
    );
    h.vm.send('test');
    final pending = h.state.messages.last;
    await tester.pump(const Duration(milliseconds: 700));
    h.api.page!.complete({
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
      h.state.messages
          .where((m) => m.clientTempId == pending.clientTempId)
          .length,
      1,
    );
    expect(h.state.messages.last.id, 'confirmed');
    expect(h.state.messages.last.sendFailed, false);
    h.dispose();
  });

  test('removing draft attachment does not send or change messages', () {
    final file = OchatAttachment.fromJson({'id': 'file', 'filename': 'a.pdf'});
    h.vm.seed(h.state.copyWith(draftAttachments: [file]));
    h.vm.removeDraftAttachment(file);
    expect(h.state.draftAttachments, isEmpty);
    expect(h.state.messages.single.id, 'last');
  });

  testWidgets('server ack replaces the pending message', (tester) async {
    final h = ChatHarness();
    await h.vm.start();
    h.vm.seed(
      h.state.copyWith(
        selectedChannel: const OchatChannel(id: 'room', name: '일반'),
      ),
    );
    expect(h.vm.send('안녕'), isTrue);
    final pending = h.state.messages.single;
    expect(h.socket!.sent.single.message.content, '안녕');
    // OchatMessage.copyWith에 clientTempId 인자가 없어 직접 만든다.
    h.socket!.sent.single.ack(
      SendAck.success(
        OchatMessage(
          id: 'confirmed',
          clientTempId: pending.clientTempId,
          channelId: 'room',
          authorUsername: 'other',
          authorDisplayName: '상대',
          content: 'confirmed',
          createdAt: DateTime.utc(2026, 1, 1),
        ),
      ),
    );
    expect(h.state.messages.single.id, 'confirmed');
    // 700ms 뒤 동기화가 가짜 서버의 'new'를 더하므로 id로 찾는다.
    await tester.pump(const Duration(seconds: 16));
    final confirmed = h.state.messages.firstWhere((m) => m.id == 'confirmed');
    expect(confirmed.sendFailed, isFalse);
    expect(confirmed.isPending, isFalse);
    h.dispose();
  });

  test('send while disconnected is refused with a message', () async {
    await h.vm.start();
    h.socket!.connected = false;
    expect(h.vm.send('안녕'), isFalse);
    expect(h.state.error, '서버 연결 후 다시 전송해주세요.');
    expect(h.socket!.sent, isEmpty);
  });

  testWidgets('failed read mark is retried by the unread poll', (tester) async {
    final h = ChatHarness();
    await h.vm.start();
    h.vm.seed(
      h.state.copyWith(
        selectedChannel: const OchatChannel(id: 'room', name: '일반'),
        messages: [message('last')],
      ),
    );
    h.api.failRead = true;
    h.vm.setViewportAtLatest(true);
    await tester.pump();
    expect(h.api.reads, isEmpty);
    h.api.failRead = false;
    await tester.pump(const Duration(seconds: 10));
    await tester.pump();
    expect(h.api.reads, ['last']);
    h.dispose();
  });

  testWidgets('overlapping start calls leave one unread timer', (tester) async {
    final h = ChatHarness();
    final first = h.vm.start();
    final second = h.vm.start();
    await first;
    await second;
    final loads = h.api.unreadLoads;
    await tester.pump(const Duration(seconds: 10));
    expect(h.api.unreadLoads, loads + 1);
    h.dispose();
  });
}
