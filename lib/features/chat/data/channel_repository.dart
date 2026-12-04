import '../../../core/models/json_helpers.dart';
import '../../../core/models/ochat_models.dart';
import '../../../core/session/session_api.dart';
import '../domain/channel_models.dart';

/// 채널 설정(멤버, 별칭, 이름, 알림 끄기)과 메시지 검색.
class ChannelRepository {
  const ChannelRepository(this._api);
  final SessionApi _api;
  String _base(String channelId) => '/api/channels/${seg(channelId)}';

  Future<List<ChannelMember>> members(String channelId) async => jsonList(
    (await _api.get('${_base(channelId)}/members'))['members'],
    ChannelMember.fromJson,
  );
  Future<void> invite(String channelId, List<String> usernames) =>
      _api.post('${_base(channelId)}/members', {'usernames': usernames});
  Future<void> removeMember(String channelId, String username) =>
      _api.delete('${_base(channelId)}/members/${seg(username)}');
  Future<void> transferOwner(String channelId, String username) =>
      _api.put('${_base(channelId)}/owner', {'username': username});

  Future<void> setAlias(String channelId, String alias) =>
      _api.put('${_base(channelId)}/alias', {'alias': alias});
  Future<void> clearAlias(String channelId) =>
      _api.delete('${_base(channelId)}/alias');
  Future<void> rename(String channelId, String name) =>
      _api.put('${_base(channelId)}/rename', {'name': name});

  Future<bool> isMuted(String channelId) async {
    final ids = (await _api.get('/api/notification-mutes'))['mutedChannelIds'];
    return ids is List && ids.contains(channelId);
  }

  Future<void> setMuted(String channelId, bool muted) => muted
      ? _api.put('/api/notification-mutes/${seg(channelId)}', {'muted': true})
      : _api.delete('/api/notification-mutes/${seg(channelId)}');

  /// [channelId]를 주면 그 채널 안에서만 찾는다.
  Future<List<OchatMessage>> search(
    String query, {
    String? channelId,
  }) async => jsonList(
    (await _api.get(
      '/api/messages/search?q=${Uri.encodeQueryComponent(query)}&limit=100'
      '${channelId == null ? '' : '&channelId=${Uri.encodeQueryComponent(channelId)}'}',
    ))['messages'],
    OchatMessage.fromJson,
  );

  /// 특정 메시지 앞뒤 대화.
  Future<List<OchatMessage>> context(
    String channelId,
    String messageId,
  ) async => jsonList(
    (await _api.get(
      '${_base(channelId)}/messages/${seg(messageId)}/context',
    ))['messages'],
    OchatMessage.fromJson,
  );
}
