import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ochat_app/core/models/ochat_models.dart';
import 'package:ochat_app/core/session/ochat_session.dart';
import 'package:ochat_app/features/chat/data/chat_socket.dart';
import 'package:ochat_app/features/chat/presentation/channel_directory_view_model.dart';
import 'package:ochat_app/features/chat/presentation/chat_view_model.dart';
import 'fake_chat_api.dart';
import 'fake_chat_socket.dart';

/// 채팅 ViewModel 둘을 가짜 서버와 가짜 소켓으로 띄운다.
///
/// 두 Provider는 [container]의 구독으로 살려 두므로 테스트 중간에 폐기되지
/// 않는다. [dispose]는 여러 번 불러도 된다.
class ChatHarness {
  ChatHarness({FakeChatApi? api}) : this._(api ?? FakeChatApi());

  ChatHarness._(this.api)
    : session = OchatSession(api: api)
        ..serverUrl = 'https://test.invalid'
        ..user = const OchatUser(username: 'me', displayName: '나') {
    container = ProviderContainer(
      overrides: [
        chatSocketFactoryProvider.overrideWithValue(({
          required serverUrl,
          required cookie,
          required listener,
        }) {
          final created = FakeChatSocket(listener: listener);
          sockets.add(created);
          socket = created;
          return created;
        }),
      ],
    );
    container.listen(channelDirectoryProvider(session), (_, _) {});
    container.listen(chatViewModelProvider(session), (_, _) {});
  }

  final FakeChatApi api;
  final OchatSession session;
  late final ProviderContainer container;

  /// 가장 최근에 만든 소켓. `start()` 뒤에 채워진다.
  FakeChatSocket? socket;
  final sockets = <FakeChatSocket>[];
  bool _disposed = false;

  ChatViewModel get vm =>
      container.read(chatViewModelProvider(session).notifier);
  ChatState get state => container.read(chatViewModelProvider(session));
  ChannelDirectoryViewModel get directoryVm =>
      container.read(channelDirectoryProvider(session).notifier);
  ChannelDirectoryState get directory =>
      container.read(channelDirectoryProvider(session));

  /// container, session 순서로 해제한다.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    container.dispose();
    session.dispose();
  }
}
