import 'package:ochat_app/core/models/ochat_models.dart';
import 'package:ochat_app/features/chat/data/chat_socket.dart';

/// 서버에 연결하지 않고 호출 내역만 기록하는 소켓.
class FakeChatSocket implements ChatSocket {
  FakeChatSocket({required this.listener});
  final ChatSocketListener listener;

  @override
  bool connected = true;
  final joined = <String>[];
  final active = <String?>[];
  final sent = <({OchatMessage message, void Function(SendAck) ack})>[];
  bool disposed = false;

  @override
  void joinChannel(String channelId) => joined.add(channelId);

  @override
  void setActiveChannel(String? channelId) => active.add(channelId);

  @override
  void sendMessage(OchatMessage message, void Function(SendAck) onAck) =>
      sent.add((message: message, ack: onAck));

  @override
  void dispose() => disposed = true;
}
