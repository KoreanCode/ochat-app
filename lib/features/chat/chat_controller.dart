import 'dart:async';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import '../../core/api/ochat_api.dart';
import '../../core/models/ochat_models.dart';
import '../../core/session/ochat_session.dart';

class ChatController extends ChangeNotifier {
  ChatController(this.session);
  final OchatSession session;
  List<OchatChannel> channels = const [];
  List<OchatDmChannel> directChannels = const [];
  Map<String, int> unreadChannelCounts = const {};
  Set<String> onlineUsernames = const {};
  List<OchatMessage> messages = const [];
  OchatChannel? selectedChannel;
  bool loadingChannels = false;
  bool loadingOlder = false;
  bool hasOlder = true;
  bool loadingMessages = false;
  String? error;
  io.Socket? _socket;
  bool _disposed = false;
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  Timer? _refreshTimer;
  Timer? _unreadRefreshTimer;
  final Map<String, OchatUser> _usersByUsername = {};

  int entryRevision = 0;
  String? entryUnreadMessageId;
  String? entryTargetMessageId;
  bool preparingEntry = false;
  List<OchatAttachment> draftAttachments = const [];
  bool uploadingAttachments = false;

  void removeDraftAttachment(OchatAttachment file) {
    draftAttachments = draftAttachments.where((a) => a != file).toList();
    notifyListeners();
  }

  bool _viewportAtLatest = false;
  bool _appActive = true;
  final Map<String, String> _readCursors = {};
  final Set<String> _readsInFlight = {};
  final Map<String, Timer> _sendTimers = {};
  final Map<String, int> _sendAttempts = {};
  final Set<int> _syncRevisions = {};
  String? _announcedActiveChannel;

  void setViewportAtLatest(bool value) {
    _viewportAtLatest = value;
    final active = value && _appActive ? selectedChannel?.id : null;
    if (_announcedActiveChannel != active) {
      _announcedActiveChannel = active;
      _socket?.emit('active-channel', {'channelId': active});
    }
    if (value) markVisibleMessagesRead();
  }

  void setAppActive(bool value) {
    _appActive = value;
    setViewportAtLatest(_viewportAtLatest);
    if (value) synchronizeMessages();
  }

  Future<void> markVisibleMessagesRead() async {
    final channel = selectedChannel;
    if (!_disposed &&
        _appActive &&
        _viewportAtLatest &&
        !preparingEntry &&
        channel != null) {
      try {
        await _markSelectedChannelRead(channel);
      } catch (_) {
        // Leave unread counts intact; a later visible update can retry.
      }
    }
  }

  Future<void> synchronizeMessages() async {
    final channel = selectedChannel;
    final url = session.serverUrl;
    final revision = entryRevision;
    if (_disposed || url == null || channel == null || preparingEntry) return;
    final confirmed = messages.where((m) => !m.id.startsWith('local-'));
    if (confirmed.isEmpty) {
      await loadMessages(channel);
      return;
    }
    if (!_syncRevisions.add(revision)) return;
    var cursor = confirmed.last.createdAt.toUtc().toIso8601String();
    try {
      while (!_disposed &&
          selectedChannel?.id == channel.id &&
          revision == entryRevision) {
        final result = await session.api.request(
          url,
          '/api/channels/${Uri.encodeComponent(channel.id)}/messages?after=${Uri.encodeQueryComponent(cursor)}&limit=200',
        );
        if (_disposed ||
            revision != entryRevision ||
            selectedChannel?.id != channel.id) {
          return;
        }
        final incoming = (result['messages'] as List? ?? [])
            .whereType<Map>()
            .map(
              (m) => _withProfile(
                OchatMessage.fromJson(Map<String, dynamic>.from(m)),
              ),
            )
            .toList();
        messages = _merge(messages, incoming);
        notifyListeners();
        if (incoming.isEmpty || result['hasMore'] != true) break;
        final next = incoming.last.createdAt.toUtc().toIso8601String();
        if (next == cursor) break;
        cursor = next;
      }
      await refreshUnreadChannelCounts();
    } on ApiUnauthorizedException {
      await session.logout();
    } catch (_) {
      error = '메시지 동기화에 실패했습니다. 다시 연결해주세요.';
      notifyListeners();
    } finally {
      _syncRevisions.remove(revision);
    }
  }

  bool aiBusy = false;
  OchatMessage? replyingTo;
  List<OchatUser> get mentionUsers => _usersByUsername.values.toList();
  void replyTo(OchatMessage? message) {
    replyingTo = message;
    notifyListeners();
  }

  bool get connected => _socket?.connected == true;
  Future<void> start() async {
    _unreadRefreshTimer?.cancel();
    await _refreshProfiles();
    await refreshDirectChannels();
    await refreshOnlineUsers();
    await refreshChannels();
    await refreshUnreadChannelCounts();
    _unreadRefreshTimer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => refreshUnreadChannelCounts(),
    );
    _connectSocket();
  }

  Future<void> refreshOnlineUsers() async {
    final url = session.serverUrl;
    if (url == null) return;
    try {
      onlineUsernames = await session.api.onlineUsernames(url);
      notifyListeners();
    } on ApiUnauthorizedException {
      await session.logout();
    } catch (_) {
      error = '서버 연결을 확인해주세요.';
      notifyListeners();
    }
  }

  Future<void> refreshDirectChannels() async {
    final url = session.serverUrl;
    if (url == null) return;
    try {
      directChannels = await session.api.directChannels(url);
      notifyListeners();
    } on ApiUnauthorizedException {
      await session.logout();
    } catch (_) {
      error = '서버 연결을 확인해주세요.';
      notifyListeners();
    }
  }

  Future<void> refreshUnreadChannelCounts() async {
    final url = session.serverUrl;
    if (url == null) return;
    try {
      unreadChannelCounts = await session.api.unreadChannelCounts(url);
      notifyListeners();
    } on ApiUnauthorizedException {
      await session.logout();
    } catch (_) {
      error = '서버 연결을 확인해주세요.';
      notifyListeners();
    }
  }

  Future<void> selectDirectChannel(OchatDmChannel channel) => selectChannel(
    OchatChannel(
      id: channel.id,
      name: channel.otherDisplayName,
      displayName: channel.otherDisplayName,
    ),
  );

  Future<void> refreshChannels() async {
    final url = session.serverUrl;
    if (url == null) return;
    loadingChannels = true;
    error = null;
    notifyListeners();
    try {
      channels = await session.api.channels(url);
      final previous = selectedChannel;
      final currentId = previous?.id;
      selectedChannel =
          channels.where((c) => c.id == currentId).firstOrNull ??
          (directChannels.any((c) => c.id == currentId) ? previous : null);
      if (selectedChannel?.id != currentId) messages = const [];
      if (selectedChannel != null) {
        _socket?.emit('join-channel', {'channelId': selectedChannel!.id});
        await loadMessages(selectedChannel!);
      }
    } on ApiUnauthorizedException {
      await session.logout();
    } on ApiException catch (exception) {
      error = exception.message;
    } finally {
      loadingChannels = false;
      notifyListeners();
    }
  }

  Future<void> selectChannel(OchatChannel channel) async {
    entryTargetMessageId = null;
    if (selectedChannel?.id == channel.id) {
      if (preparingEntry) return;
      entryRevision++;
      entryUnreadMessageId = null;
      notifyListeners();
      return;
    }
    final revision = ++entryRevision;
    draftAttachments = const [];
    _viewportAtLatest = false;
    entryUnreadMessageId = null;
    selectedChannel = channel;
    preparingEntry = true;
    messages = const [];
    replyingTo = null;
    hasOlder = true;
    notifyListeners();
    // Capture the server's current count before active-channel/read events
    // clear it. The entry anchor must survive subsequent read acknowledgments.
    await refreshUnreadChannelCounts();
    if (revision != entryRevision || selectedChannel?.id != channel.id) return;
    final unread = unreadChannelCounts[channel.id] ?? 0;
    _socket?.emit('join-channel', {'channelId': channel.id});
    _socket?.emit('active-channel', {'channelId': null});
    notifyListeners();
    await loadMessages(channel);
    if (revision != entryRevision || selectedChannel?.id != channel.id) return;
    bool eligible(OchatMessage m) =>
        m.type == 'user' &&
        m.authorUsername != session.user?.username &&
        !m.isDeleted;
    while (unread > messages.where(eligible).length &&
        hasOlder &&
        error == null) {
      final count = messages.length;
      await loadOlder();
      if (revision != entryRevision || selectedChannel?.id != channel.id) {
        return;
      }
      if (messages.length == count) break;
    }
    final candidates = messages.where(eligible).toList();
    if (unread > 0 && candidates.isNotEmpty) {
      entryUnreadMessageId =
          candidates[(candidates.length - unread).clamp(
                0,
                candidates.length - 1,
              )]
              .id;
    }
    preparingEntry = false;
    notifyListeners();
  }

  void showChannelList() {
    entryTargetMessageId = null;
    _viewportAtLatest = false;
    entryRevision++;
    preparingEntry = false;
    _socket?.emit('active-channel', {'channelId': null});
    selectedChannel = null;
    messages = const [];
    error = null;
    notifyListeners();
  }

  Future<void> openMessageContext(OchatMessage target) async {
    final url = session.serverUrl;
    if (url == null) return;
    if (selectedChannel?.id != target.channelId) {
      await selectChannel(
        OchatChannel(
          id: target.channelId,
          name:
              channels
                  .where((c) => c.id == target.channelId)
                  .firstOrNull
                  ?.label ??
              '채팅',
        ),
      );
    }
    final revision = entryRevision;
    final result = await session.api.request(
      url,
      '/api/channels/${Uri.encodeComponent(target.channelId)}/messages/${Uri.encodeComponent(target.id)}/context',
    );
    if (_disposed ||
        entryRevision != revision ||
        selectedChannel?.id != target.channelId) {
      return;
    }
    messages = _merge(
      messages,
      (result['messages'] as List? ?? [])
          .whereType<Map>()
          .map(
            (m) => _withProfile(
              OchatMessage.fromJson(Map<String, dynamic>.from(m)),
            ),
          )
          .toList(),
    );
    if (messages.any((m) => m.id == target.id)) {
      _viewportAtLatest = false;
      entryTargetMessageId = target.id;
      entryRevision++;
      notifyListeners();
    }
  }

  Future<void> _markSelectedChannelRead(OchatChannel channel) async {
    final url = session.serverUrl;
    final lastMessageId =
        messages.where((m) => !m.id.startsWith('local-')).lastOrNull?.id ?? '';
    if (url == null || lastMessageId.isEmpty) return;
    if (_readCursors[channel.id] == lastMessageId ||
        _readsInFlight.contains(channel.id)) {
      return;
    }
    _readsInFlight.add(channel.id);
    try {
      await session.api.markChannelRead(url, channel.id, lastMessageId);
      if (_disposed) return;
      _readCursors[channel.id] = lastMessageId;
      if (selectedChannel?.id == channel.id &&
          messages.lastOrNull?.id == lastMessageId) {
        unreadChannelCounts = Map<String, int>.from(unreadChannelCounts)
          ..remove(channel.id);
        notifyListeners();
      }
    } finally {
      _readsInFlight.remove(channel.id);
    }
  }

  Future<void> loadMessages(OchatChannel channel) async {
    final url = session.serverUrl;
    if (url == null) return;
    loadingMessages = true;
    error = null;
    notifyListeners();
    try {
      final result = (await session.api.messages(
        url,
        channel.id,
      )).map(_withProfile).toList();
      if (selectedChannel?.id == channel.id) {
        messages = _merge(messages, result);
      }
    } on ApiUnauthorizedException {
      await session.logout();
    } on ApiException catch (exception) {
      error = exception.message;
    } finally {
      if (selectedChannel?.id == channel.id) loadingMessages = false;
      notifyListeners();
    }
  }

  Future<List<OchatUser>> participants() async {
    final url = session.serverUrl;
    if (url == null) return const [];
    try {
      final users = await session.api.users(url);
      _usersByUsername
        ..clear()
        ..addEntries(users.map((user) => MapEntry(user.username, user)));
      return users;
    } on ApiUnauthorizedException {
      await session.logout();
      return const [];
    }
  }

  Future<void> openDirectMessage(OchatUser user) async {
    final url = session.serverUrl;
    if (url == null || user.username == session.user?.username) return;
    try {
      final channelId = await session.api.openDirectMessage(url, user.username);
      await refreshDirectChannels();
      await selectChannel(
        OchatChannel(
          id: channelId,
          name: user.displayName,
          displayName: user.displayName,
        ),
      );
    } on ApiUnauthorizedException {
      await session.logout();
    } on ApiException catch (exception) {
      error = exception.message;
      notifyListeners();
    }
  }

  Future<bool> createChannel(String name, {bool isPrivate = false}) async {
    final url = session.serverUrl;
    if (url == null || name.trim().isEmpty) return false;
    try {
      final created = await session.api.createChannel(
        url,
        name,
        isPrivate: isPrivate,
      );
      channels = [
        ...channels.where((channel) => channel.id != created.id),
        created,
      ];
      await selectChannel(created);
      return true;
    } on ApiUnauthorizedException {
      await session.logout();
      return false;
    } on ApiException catch (exception) {
      error = exception.message;
      notifyListeners();
      return false;
    }
  }

  bool get canCreateChannels {
    final role = session.user?.role;
    return role == 'master' || role == 'sub-master';
  }

  Future<void> _refreshProfiles() async {
    await participants();
  }

  OchatMessage _withProfile(OchatMessage message) => message.copyWith(
    authorAvatar:
        _usersByUsername[message.authorUsername]?.avatar ??
        message.authorAvatar,
  );

  Future<void> attachFiles() async {
    final channel = selectedChannel;
    final url = session.serverUrl;
    if (channel == null || url == null || uploadingAttachments) return;
    final revision = entryRevision;
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    if (_disposed || revision != entryRevision) return;
    uploadingAttachments = true;
    notifyListeners();
    try {
      final files = result.files.take(5).map((file) {
        final bytes = file.bytes;
        if (bytes == null) throw const ApiException('선택한 파일을 읽을 수 없습니다.');
        final mimeType = switch (file.extension?.toLowerCase()) {
          'png' => 'image/png',
          'jpg' || 'jpeg' => 'image/jpeg',
          'gif' => 'image/gif',
          'webp' => 'image/webp',
          'pdf' => 'application/pdf',
          _ => 'application/octet-stream',
        };
        return (
          filename: file.name,
          mimeType: mimeType,
          base64: 'data:$mimeType;base64,${base64Encode(bytes)}',
        );
      }).toList();
      final attachments = await session.api.uploadFiles(url, files);
      if (!_disposed &&
          revision == entryRevision &&
          selectedChannel?.id == channel.id) {
        draftAttachments = [...draftAttachments, ...attachments];
        notifyListeners();
      }
    } on ApiException catch (exception) {
      error = exception.message;
      notifyListeners();
    } catch (_) {
      error = '파일을 첨부하지 못했습니다.';
      notifyListeners();
    } finally {
      uploadingAttachments = false;
      notifyListeners();
    }
  }

  bool send(String content, {List<OchatAttachment> attachments = const []}) {
    if (uploadingAttachments) return false;
    if (attachments.isEmpty) attachments = draftAttachments;
    if (!connected) {
      error = '서버 연결 후 다시 전송해주세요.';
      notifyListeners();
      return false;
    }
    final channel = selectedChannel;
    final user = session.user;
    if (channel == null ||
        user == null ||
        (content.trim().isEmpty && attachments.isEmpty)) {
      return false;
    }
    final tempId = '${DateTime.now().microsecondsSinceEpoch}-${user.username}';
    final optimistic = OchatMessage(
      id: 'local-$tempId',
      clientTempId: tempId,
      channelId: channel.id,
      authorUsername: user.username,
      authorDisplayName: user.displayName,
      content: content.trim(),
      createdAt: DateTime.now(),
      authorAvatar: user.avatar,
      attachments: attachments,
      isPending: true,
      parentMessageId: replyingTo?.id,
    );
    messages = [...messages, optimistic];
    draftAttachments = const [];
    notifyListeners();
    replyingTo = null;
    _transmit(optimistic);
    return true;
  }

  bool retryMessage(OchatMessage message) {
    if (!connected ||
        message.channelId != selectedChannel?.id ||
        message.authorUsername != session.user?.username ||
        !message.sendFailed ||
        message.clientTempId == null) {
      return false;
    }
    error = null;
    messages = messages
        .map(
          (m) => m.id == message.id
              ? m.copyWith(isPending: true, sendFailed: false)
              : m,
        )
        .toList();
    notifyListeners();
    _transmit(message);
    return true;
  }

  void _transmit(OchatMessage message) {
    final tempId = message.clientTempId!;
    final channelId = message.channelId;
    final attempt = (_sendAttempts[tempId] ?? 0) + 1;
    _sendAttempts[tempId] = attempt;
    _sendTimers.remove(tempId)?.cancel();
    void fail(String reason) {
      if (_disposed || selectedChannel?.id != channelId) return;
      if (!messages.any((m) => m.clientTempId == tempId && m.isPending)) return;
      error = reason;
      messages = messages
          .map(
            (m) => m.clientTempId == tempId
                ? m.copyWith(isPending: false, sendFailed: true)
                : m,
          )
          .toList();
      notifyListeners();
    }

    _sendTimers[tempId] = Timer(const Duration(seconds: 15), () {
      _sendTimers.remove(tempId);
      fail('전송 확인 시간이 초과됐습니다. 메시지를 길게 눌러 재전송해주세요.');
    });
    _socket?.emitWithAck(
      'send-message',
      {
        'channelId': channelId,
        'content': message.content,
        'clientTempId': tempId,
        'parentMessageId': ?message.parentMessageId,
        if (message.attachments.isNotEmpty)
          'attachments': message.attachments
              .map((attachment) => attachment.toJson())
              .toList(),
      },
      ack: (data) {
        if (_sendAttempts[tempId] != attempt) return;
        _sendTimers.remove(tempId)?.cancel();
        if (_disposed || selectedChannel?.id != channelId) return;
        if (data is Map && data['success'] == true && data['message'] is Map) {
          messages = _merge(messages, [
            OchatMessage.fromJson(Map<String, dynamic>.from(data['message'])),
          ]);
        } else {
          final reason = data is Map
              ? (data['error'] ?? '메시지 전송 실패').toString()
              : '메시지 전송 실패';
          fail(reason);
        }
        notifyListeners();
      },
    );
    _refreshTimer?.cancel();
    _refreshTimer = Timer(
      const Duration(milliseconds: 700),
      synchronizeMessages,
    );
  }

  List<OchatMessage> _merge(
    List<OchatMessage> existing,
    List<OchatMessage> incoming,
  ) {
    final byId = <String, OchatMessage>{
      for (final message in existing) message.id: message,
    };
    final serverTempIds = incoming
        .map((message) => message.clientTempId)
        .whereType<String>()
        .toSet();
    for (final id in serverTempIds) {
      _sendTimers.remove(id)?.cancel();
      _sendAttempts.remove(id);
    }
    byId.removeWhere(
      (_, message) =>
          message.clientTempId != null &&
          serverTempIds.contains(message.clientTempId),
    );
    for (final message in incoming) {
      byId[message.id] = message;
    }
    final result = byId.values.toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return result;
  }

  void _connectSocket() {
    final url = session.serverUrl;
    if (url == null || _socket != null) return;
    final options = <String, dynamic>{
      'path': '/socket.io',
      'transports': ['websocket'],
      'autoConnect': true,
      'reconnection': true,
      if (session.api.cookie != null)
        'extraHeaders': {'Cookie': session.api.cookie!},
    };
    _socket = io.io(url, options);
    _socket!.onConnect((_) {
      _announcedActiveChannel = null;
      if (selectedChannel != null) {
        _socket!.emit('join-channel', {'channelId': selectedChannel!.id});
      }
      refreshUnreadChannelCounts();
      synchronizeMessages();
      setViewportAtLatest(_viewportAtLatest);
    });
    _socket!.on('new-message', (data) {
      if (data is! Map) return;
      final message = _withProfile(
        OchatMessage.fromJson(Map<String, dynamic>.from(data)),
      );
      if (message.channelId == selectedChannel?.id) {
        messages = _merge(messages, [message]);
        refreshUnreadChannelCounts();
        notifyListeners();
      } else {
        refreshUnreadChannelCounts();
      }
    });
    for (final event in ['message-edited', 'message-deleted']) {
      _socket!.on(event, (data) {
        if (data is! Map) return;
        final message = OchatMessage.fromJson(Map<String, dynamic>.from(data));
        if (message.channelId == selectedChannel?.id) {
          messages = _merge(messages, [message]);
          notifyListeners();
        }
      });
    }
    _socket!.on('ai-stream-start', (data) {
      if (data is! Map || data['channelId'] != selectedChannel?.id) return;
      aiBusy = true;
      messages = _merge(messages, [
        OchatMessage(
          id: data['messageId'].toString(),
          channelId: data['channelId'].toString(),
          authorUsername: 'ai-assistant',
          authorDisplayName: 'AI 비서',
          content: '',
          createdAt: DateTime.now(),
        ),
      ]);
      notifyListeners();
    });
    _socket!.on('ai-stream-chunk', (data) {
      if (data is! Map) return;
      messages = messages
          .map(
            (m) => m.id == data['messageId']
                ? m.copyWith(
                    content: m.content + (data['chunk'] ?? '').toString(),
                  )
                : m,
          )
          .toList();
      notifyListeners();
    });
    _socket!.on('ai-stream-end', (data) {
      if (data is! Map) return;
      aiBusy = false;
      messages = messages
          .map(
            (m) => m.id == data['messageId']
                ? m.copyWith(
                    content: data['fullContent']?.toString() ?? m.content,
                  )
                : m,
          )
          .toList();
      notifyListeners();
    });
    _socket!.on('ai-stream-cancel', (_) {
      aiBusy = false;
      notifyListeners();
    });
    _socket!.on('ai-error', (data) {
      aiBusy = false;
      error = data is Map ? data['error']?.toString() : 'AI 요청에 실패했습니다.';
      notifyListeners();
    });
    _socket!.on('kicked', (_) => session.logout());
    _socket!.on('user-profile-updated', (_) async {
      await _refreshProfiles();
      messages = messages.map(_withProfile).toList();
      notifyListeners();
    });
    _socket!.on('messages-read', (data) {
      if (data is Map && data['channelId'] == selectedChannel?.id) {
        loadMessages(selectedChannel!);
      }
    });
    _socket!.on('channel-members-changed', (_) => refreshChannels());
    _socket!.on('unread-summary-changed', (_) => refreshUnreadChannelCounts());
    _socket!.on('channel-message-hint', (_) => refreshUnreadChannelCounts());
    _socket!.on('channel-created', (_) => refreshChannels());
    _socket!.on('channel-renamed', (_) => refreshChannels());
    _socket!.on('channel-deleted', (_) => refreshChannels());
    _socket!.on('online-users', (data) {
      if (data is List) {
        onlineUsernames = data
            .whereType<Map>()
            .map((value) => value['username']?.toString() ?? '')
            .where((username) => username.isNotEmpty)
            .toSet();
        notifyListeners();
      }
    });
  }

  Future<void> loadOlder() async {
    if (loadingOlder ||
        !hasOlder ||
        messages.isEmpty ||
        selectedChannel == null) {
      return;
    }
    final channel = selectedChannel!;
    loadingOlder = true;
    notifyListeners();
    try {
      final result = await session.api.request(
        session.serverUrl!,
        '/api/channels/${Uri.encodeComponent(channel.id)}/messages?before=${Uri.encodeQueryComponent(messages.first.createdAt.toUtc().toIso8601String())}&limit=50',
      );
      if (selectedChannel?.id != channel.id) return;
      messages = _merge(
        messages,
        (result['messages'] as List? ?? [])
            .map((v) => OchatMessage.fromJson(Map<String, dynamic>.from(v)))
            .toList(),
      );
      hasOlder = result['hasMore'] == true;
    } catch (_) {
      error = '이전 메시지를 불러오지 못했습니다.';
    } finally {
      loadingOlder = false;
      notifyListeners();
    }
  }

  Future<void> reorderChannels(int oldIndex, int newIndex) async {
    final reordered = [...channels];
    if (newIndex > oldIndex) newIndex--;
    final moved = reordered.removeAt(oldIndex);
    reordered.insert(newIndex, moved);
    await session.api.request(
      session.serverUrl!,
      '/api/channels/order',
      method: 'PUT',
      body: {'orderedIds': reordered.map((c) => c.id).toList()},
    );
    channels = reordered;
    notifyListeners();
  }

  void summarize() {
    if (!connected || selectedChannel == null || aiBusy) return;
    aiBusy = true;
    _socket!.emit('summarize-unread', {'channelId': selectedChannel!.id});
    notifyListeners();
  }

  Future<void> editMessage(OchatMessage message, String content) async {
    await session.api.request(
      session.serverUrl!,
      '/api/messages/${Uri.encodeComponent(message.id)}',
      method: 'PATCH',
      body: {'content': content},
    );
    if (selectedChannel != null) await loadMessages(selectedChannel!);
  }

  Future<void> deleteMessage(OchatMessage message) async {
    await session.api.request(
      session.serverUrl!,
      '/api/messages/${Uri.encodeComponent(message.id)}',
      method: 'DELETE',
    );
    if (selectedChannel != null) await loadMessages(selectedChannel!);
  }

  @override
  void dispose() {
    _disposed = true;
    _refreshTimer?.cancel();
    _unreadRefreshTimer?.cancel();
    _socket?.dispose();
    for (final timer in _sendTimers.values) {
      timer.cancel();
    }
    _sendTimers.clear();
    _sendAttempts.clear();
    super.dispose();
  }
}

extension IterableFirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
