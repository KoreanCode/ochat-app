import 'dart:async';
import 'package:ochat_app/core/api/ochat_api.dart';
import 'package:ochat_app/core/models/ochat_models.dart';

/// 채팅 화면이 부르는 서버 호출을 필드 값으로 대신하는 가짜.
class FakeChatApi extends OchatApi {
  List<OchatChannel> channelList = const [];
  List<OchatDmChannel> directList = const [];
  Map<String, int> unread = const {};
  Set<String> online = const {};
  List<OchatUser> userList = const [];
  List<OchatMessage> recentMessages = const [];

  /// markChannelRead가 받은 메시지 id.
  final reads = <String>[];
  bool failRead = false;

  /// 있으면 [request] 응답을 이 값이 끝날 때까지 늦춘다.
  Completer<Map<String, dynamic>>? page;

  /// `/api/channels/order`로 받은 `orderedIds`.
  final orders = <List<dynamic>>[];
  int directLoads = 0;
  int unreadLoads = 0;
  Object? unreadError;
  Object? channelsError;

  @override
  Future<List<OchatChannel>> channels(String serverUrl) async {
    final error = channelsError;
    if (error != null) throw error;
    final pending = page;
    if (pending != null) await pending.future;
    return channelList;
  }

  @override
  Future<List<OchatDmChannel>> directChannels(String serverUrl) async {
    directLoads++;
    return directList;
  }

  @override
  Future<Map<String, int>> unreadChannelCounts(String serverUrl) async {
    unreadLoads++;
    final error = unreadError;
    if (error != null) throw error;
    return unread;
  }

  @override
  Future<Set<String>> onlineUsernames(String serverUrl) async => online;

  @override
  Future<List<OchatUser>> users(String serverUrl) async => userList;

  @override
  Future<List<OchatMessage>> messages(
    String serverUrl,
    String channelId,
  ) async => recentMessages;

  @override
  Future<void> markChannelRead(
    String serverUrl,
    String channelId,
    String messageId,
  ) async {
    if (failRead) throw const ApiException('실패');
    reads.add(messageId);
  }

  @override
  Future<Map<String, dynamic>> request(
    String serverUrl,
    String path, {
    String method = 'GET',
    Map<String, dynamic>? body,
  }) async {
    if (path == '/api/channels/order') {
      orders.add(List<dynamic>.of(body!['orderedIds'] as List));
      return {'success': true};
    }
    return page?.future ??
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
}
