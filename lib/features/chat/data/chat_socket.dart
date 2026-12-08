import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import '../../../core/models/ochat_models.dart';

/// 서버가 보내는 실시간 이벤트를 받는 쪽이 구현한다.
///
/// 이벤트 이름과 payload 해석은 [ChatSocket]이 맡고, 받는 쪽은 의미만 다룬다.
abstract interface class ChatSocketListener {
  /// 처음 연결됐거나 다시 연결됐다.
  void onSocketConnected();
  void onNewMessage(OchatMessage message);

  /// 수정되거나 삭제된 메시지의 최신 상태.
  void onMessageChanged(OchatMessage message);
  void onMessagesRead(String channelId);
  void onAiStreamStarted(String channelId, String messageId);
  void onAiStreamChunk(String messageId, String chunk);

  /// [fullContent]가 있으면 조각을 이어 붙인 값 대신 그 값을 쓴다.
  void onAiStreamEnded(String messageId, String? fullContent);
  void onAiStreamCancelled();
  void onAiError(String? message);

  /// 채널 생성, 이름 변경, 삭제, 멤버 변경.
  void onChannelsChanged();

  /// 다른 사람이 나와의 DM을 열었다.
  void onDmOpened();

  /// 예약한 시각이 된 일정.
  void onScheduleAlert(OchatSchedule schedule);
  void onUnreadChanged();
  void onOnlineUsers(Set<String> usernames);
  void onProfileUpdated();

  /// 관리자가 접속을 끊었거나 세션이 무효가 됐다.
  void onKicked();
}

/// 메시지 전송에 대한 서버 응답.
class SendAck {
  const SendAck.success(OchatMessage this.message) : error = null;
  const SendAck.failure(String this.error) : message = null;
  final OchatMessage? message;
  final String? error;
}

typedef ChatSocketFactory =
    ChatSocket Function({
      required String serverUrl,
      required String? cookie,
      required ChatSocketListener listener,
    });

/// 테스트에서 가짜 소켓으로 바꿔 끼울 수 있게 생성 지점을 Provider로 둔다.
final chatSocketFactoryProvider = Provider<ChatSocketFactory>(
  (ref) => ChatSocket.new,
);

/// 로그인 세션 하나가 쓰는 Socket.IO 연결.
class ChatSocket {
  ChatSocket({
    required String serverUrl,
    required String? cookie,
    required ChatSocketListener listener,
  }) : _socket = io.io(serverUrl, <String, dynamic>{
         'path': '/socket.io',
         'transports': ['websocket'],
         // 라이브러리는 서버 주소별로 연결을 재사용하며 첫 연결의 쿠키를 계속 쓴다.
         // 다시 로그인한 세션이 이전 쿠키로 붙지 않도록 항상 새 연결을 만든다.
         'forceNew': true,
         'autoConnect': true,
         'reconnection': true,
         if (cookie != null) 'extraHeaders': {'Cookie': cookie},
       }) {
    _listen(listener);
  }

  final io.Socket _socket;
  bool get connected => _socket.connected;

  void joinChannel(String channelId) =>
      _socket.emit('join-channel', {'channelId': channelId});

  /// 지금 보고 있는 채널을 알린다. 보고 있지 않으면 null.
  void setActiveChannel(String? channelId) =>
      _socket.emit('active-channel', {'channelId': channelId});

  /// 서버 응답이 오면 [onAck]을 부른다. 응답이 없을 때의 제한 시간은 호출한 쪽이 잰다.
  void sendMessage(OchatMessage message, void Function(SendAck) onAck) =>
      _socket.emitWithAck(
        'send-message',
        {
          'channelId': message.channelId,
          'content': message.content,
          'clientTempId': message.clientTempId,
          'parentMessageId': ?message.parentMessageId,
          if (message.attachments.isNotEmpty)
            'attachments': [
              for (final attachment in message.attachments) attachment.toJson(),
            ],
        },
        ack: (data) {
          if (data is Map &&
              data['success'] == true &&
              data['message'] is Map) {
            onAck(
              SendAck.success(
                OchatMessage.fromJson(
                  Map<String, dynamic>.from(data['message'] as Map),
                ),
              ),
            );
          } else {
            onAck(
              SendAck.failure(
                data is Map
                    ? (data['error'] ?? '메시지 전송 실패').toString()
                    : '메시지 전송 실패',
              ),
            );
          }
        },
      );

  void dispose() => _socket.dispose();

  void _listen(ChatSocketListener listener) {
    OchatMessage? message(Object? data) => data is Map
        ? OchatMessage.fromJson(Map<String, dynamic>.from(data))
        : null;
    void on(String event, void Function(Object? data) handle) =>
        _socket.on(event, handle);

    _socket.onConnect((_) => listener.onSocketConnected());
    on('new-message', (data) {
      final value = message(data);
      if (value != null) listener.onNewMessage(value);
    });
    for (final event in const ['message-edited', 'message-deleted']) {
      on(event, (data) {
        final value = message(data);
        if (value != null) listener.onMessageChanged(value);
      });
    }
    on('messages-read', (data) {
      if (data is Map && data['channelId'] != null) {
        listener.onMessagesRead(data['channelId'].toString());
      }
    });
    on('ai-stream-start', (data) {
      if (data is Map) {
        listener.onAiStreamStarted(
          data['channelId'].toString(),
          data['messageId'].toString(),
        );
      }
    });
    on('ai-stream-chunk', (data) {
      if (data is Map) {
        listener.onAiStreamChunk(
          data['messageId'].toString(),
          (data['chunk'] ?? '').toString(),
        );
      }
    });
    on('ai-stream-end', (data) {
      if (data is Map) {
        listener.onAiStreamEnded(
          data['messageId'].toString(),
          data['fullContent']?.toString(),
        );
      }
    });
    on('ai-stream-cancel', (_) => listener.onAiStreamCancelled());
    on(
      'ai-error',
      (data) => listener.onAiError(
        data is Map ? data['error']?.toString() : 'AI 요청에 실패했습니다.',
      ),
    );
    for (final event in const [
      'channel-members-changed',
      'channel-created',
      'channel-renamed',
      'channel-deleted',
    ]) {
      on(event, (_) => listener.onChannelsChanged());
    }
    for (final event in const [
      'unread-summary-changed',
      'channel-message-hint',
    ]) {
      on(event, (_) => listener.onUnreadChanged());
    }
    on('online-users', (data) {
      if (data is List) {
        listener.onOnlineUsers(
          data
              .whereType<Map>()
              .map((value) => value['username']?.toString() ?? '')
              .where((username) => username.isNotEmpty)
              .toSet(),
        );
      }
    });
    on('dm-opened', (_) => listener.onDmOpened());
    on('schedule-alert', (data) {
      if (data is Map) {
        listener.onScheduleAlert(
          OchatSchedule.fromJson(Map<String, dynamic>.from(data)),
        );
      }
    });
    on('user-profile-updated', (_) => listener.onProfileUpdated());
    on('kicked', (_) => listener.onKicked());
  }
}
