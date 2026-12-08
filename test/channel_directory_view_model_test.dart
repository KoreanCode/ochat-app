import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ochat_app/core/api/ochat_api.dart';
import 'package:ochat_app/core/models/ochat_models.dart';
import 'package:ochat_app/core/session/ochat_session.dart';
import 'package:ochat_app/features/chat/presentation/channel_directory_view_model.dart';
import 'support/fake_chat_api.dart';

void main() {
  late FakeChatApi api;
  late OchatSession session;
  late ProviderContainer container;
  late ChannelDirectoryViewModel vm;
  late int changes;

  ChannelDirectoryState state() =>
      container.read(channelDirectoryProvider(session));

  setUp(() {
    api = FakeChatApi()
      ..directList = const [
        OchatDmChannel(
          id: 'dm1',
          otherUsername: 'kim',
          otherDisplayName: '김대리',
        ),
      ];
    session = OchatSession(api: api)..serverUrl = 'https://test.invalid';
    container = ProviderContainer();
    changes = 0;
    container.listen(channelDirectoryProvider(session), (_, _) => changes++);
    vm = container.read(channelDirectoryProvider(session).notifier);
  });

  tearDown(() {
    container.dispose();
    session.dispose();
  });

  test('refreshDirect loads the direct channel list', () async {
    await vm.refreshDirect();
    expect(api.directLoads, 1);
    expect(state().directChannels.single.otherDisplayName, '김대리');
  });

  test(
    'reorder uses the index after removal and sends the new order',
    () async {
      api.channelList = const [
        OchatChannel(id: 'a', name: 'a'),
        OchatChannel(id: 'b', name: 'b'),
        OchatChannel(id: 'c', name: 'c'),
      ];
      await vm.refreshChannels();
      await vm.reorder(0, 2);
      expect(state().channels.map((c) => c.id), ['b', 'c', 'a']);
      await vm.reorder(2, 0);
      expect(api.orders.last, ['a', 'b', 'c']);
    },
  );

  test('clearUnread removes only that channel', () async {
    api.unread = {'room': 3, 'other': 1};
    await vm.refreshUnread();
    vm.clearUnread('room');
    expect(state().unreadCounts, {'other': 1});
    expect(state().unreadTotal, 1);
  });

  test('refreshUnread with unchanged counts does not notify', () async {
    api.unread = {'room': 3};
    await vm.refreshUnread();
    final before = changes;
    await vm.refreshUnread();
    expect(changes, before);
  });

  test('setOnline with the same set does not notify', () {
    vm.setOnline({'kim'});
    final before = changes;
    vm.setOnline({'kim'});
    expect(changes, before);
    expect(state().onlineUsernames, {'kim'});
  });

  test('refreshUsers fills the profile cache', () async {
    api.userList = const [
      OchatUser(username: 'kim', displayName: '김대리', avatar: 'a.png'),
    ];
    final result = await vm.refreshUsers();
    expect(result.single.username, 'kim');
    expect(state().avatarOf('kim'), 'a.png');
  });

  test('unread failure reports the fixed connection message', () async {
    api.unreadError = const ApiException('내부 오류');
    await vm.refreshUnread();
    expect(state().error, '서버 연결을 확인해주세요.');
  });

  test('channel list failure reports the server message', () async {
    api.channelsError = const ApiException('권한이 없습니다.');
    expect(await vm.refreshChannels(), isFalse);
    expect(state().error, '권한이 없습니다.');
  });

  test('late response after dispose is ignored', () async {
    api.page = Completer();
    final pending = vm.refreshChannels();
    container.dispose();
    api.page!.complete({});
    await expectLater(pending, completes);
  });

  test('rebuild drops a response that started before it', () async {
    api
      ..page = Completer()
      ..channelList = const [OchatChannel(id: 'a', name: 'a')];
    final pending = vm.refreshChannels();
    container.invalidate(channelDirectoryProvider(session));
    expect(state().channels, isEmpty);
    api.page!.complete({});
    await pending;
    expect(state().channels, isEmpty);
  });
}
