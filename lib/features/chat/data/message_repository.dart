import '../../../core/models/json_helpers.dart';
import '../../../core/models/ochat_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/session/ochat_session.dart';
import '../../../core/session/session_api.dart';
import '../../../core/session/session_providers.dart';

final messageRepositoryProvider = Provider.autoDispose
    .family<MessageRepository, OchatSession>((ref, session) {
      ref.watch(sessionIdentityProvider(session));
      return MessageRepository(SessionApi(session));
    });

typedef MessagePage = ({List<OchatMessage> messages, bool hasMore});

/// 채널 메시지 조회와 수정. 커서는 작성 시각(UTC ISO 8601)이다.
class MessageRepository {
  const MessageRepository(this._api);
  final SessionApi _api;
  String _channel(String id) => '/api/channels/${seg(id)}';

  /// 채널의 최근 메시지(오래된 것부터).
  Future<List<OchatMessage>> recent(String channelId) =>
      _api.session.api.messages(_api.session.serverUrl ?? '', channelId);

  /// [cursor]보다 나중 메시지. 재접속 뒤 놓친 내역을 채울 때 쓴다.
  Future<MessagePage> after(
    String channelId,
    DateTime cursor, {
    int limit = 200,
  }) => _page(channelId, 'after', cursor, limit);

  /// [cursor]보다 이전 메시지.
  Future<MessagePage> before(
    String channelId,
    DateTime cursor, {
    int limit = 50,
  }) => _page(channelId, 'before', cursor, limit);

  /// 특정 메시지 앞뒤 대화.
  Future<List<OchatMessage>> context(
    String channelId,
    String messageId,
  ) async => jsonList(
    (await _api.get(
      '${_channel(channelId)}/messages/${seg(messageId)}/context',
    ))['messages'],
    OchatMessage.fromJson,
  );

  Future<void> edit(String messageId, String content) =>
      _api.patch('/api/messages/${seg(messageId)}', {'content': content});
  Future<void> delete(String messageId) =>
      _api.delete('/api/messages/${seg(messageId)}');

  Future<void> markRead(String channelId, String lastMessageId) => _api
      .session
      .api
      .markChannelRead(_api.session.serverUrl ?? '', channelId, lastMessageId);

  Future<List<OchatAttachment>> upload(
    List<({String filename, String mimeType, String base64})> files,
  ) => _api.session.api.uploadFiles(_api.session.serverUrl ?? '', files);

  Future<MessagePage> _page(
    String channelId,
    String direction,
    DateTime cursor,
    int limit,
  ) async {
    final data = await _api.get(
      '${_channel(channelId)}/messages'
      '?$direction=${Uri.encodeQueryComponent(cursor.toUtc().toIso8601String())}'
      '&limit=$limit',
    );
    return (
      messages: jsonList(data['messages'], OchatMessage.fromJson),
      hasMore: data['hasMore'] == true,
    );
  }
}
