import 'dart:async';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import '../../core/api/ochat_api.dart';
import '../../core/models/ochat_models.dart';
import '../../core/session/ochat_session.dart';
import '../../core/session/session_api.dart';
import 'data/chat_socket.dart';
import 'data/message_repository.dart';
import 'domain/message_merge.dart';
import 'domain/send_tracker.dart';

/// 채팅 화면의 상태(채널 목록, 메시지, 읽음, 전송)를 소유한다.
///
/// 실시간 이벤트는 [ChatSocket]이, 서버 조회는 [MessageRepository]가 맡고
/// 이 클래스는 그 결과를 화면 상태로 합친다.
class ChatController extends ChangeNotifier implements ChatSocketListener {
  ChatController(this.session);
  final OchatSession session;
  late final _messages = MessageRepository(SessionApi(session));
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
  ChatSocket? _socket;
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
  final _sends = SendTracker();
  final Set<int> _syncRevisions = {};
  String? _announcedActiveChannel;

  void setViewportAtLatest(bool value) {
    _viewportAtLatest = value;
    final active = value && _appActive ? selectedChannel?.id : null;
    if (_announcedActiveChannel != active) {
      _announcedActiveChannel = active;
      _socket?.setActiveChannel(active);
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
    final confirmed = messages.where((m) => !m.isLocal);
    if (confirmed.isEmpty) {
      await loadMessages(channel);
      return;
    }
    if (!_syncRevisions.add(revision)) return;
    var cursor = confirmed.last.createdAt;
    try {
      while (!_disposed &&
          selectedChannel?.id == channel.id &&
          revision == entryRevision) {
        final page = await _messages.after(channel.id, cursor);
        if (_disposed ||
            revision != entryRevision ||
            selectedChannel?.id != channel.id) {
          return;
        }
        final incoming = page.messages.map(_withProfile).toList();
        messages = _merge(messages, incoming);
        notifyListeners();
        if (incoming.isEmpty || !page.hasMore) break;
        final next = incoming.last.createdAt;
        if (next.isAtSameMomentAs(cursor)) break;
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
        _socket?.joinChannel(selectedChannel!.id);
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
    _socket?.joinChannel(channel.id);
    _socket?.setActiveChannel(null);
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
    _socket?.setActiveChannel(null);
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
    final around = await _messages.context(target.channelId, target.id);
    if (_disposed ||
        entryRevision != revision ||
        selectedChannel?.id != target.channelId) {
      return;
    }
    messages = _merge(messages, around.map(_withProfile).toList());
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
        messages.where((m) => !m.isLocal).lastOrNull?.id ?? '';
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
      final result = (await _messages.recent(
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
      if (result.files.length > maxAttachmentsPerMessage) {
        error =
            '파일은 한 번에 $maxAttachmentsPerMessage개까지 첨부할 수 있습니다. 앞의 $maxAttachmentsPerMessage개만 첨부합니다.';
      }
      final files = result.files.take(maxAttachmentsPerMessage).map((file) {
        final bytes = file.bytes;
        if (bytes == null) throw const ApiException('선택한 파일을 읽을 수 없습니다.');
        final mimeType = attachmentMimeType(file.extension);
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
      id: '$localMessagePrefix$tempId',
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

    final attempt = _sends.begin(
      tempId,
      () => fail('전송 확인 시간이 초과됐습니다. 메시지를 길게 눌러 재전송해주세요.'),
    );
    _socket?.sendMessage(message, (ack) {
      // 재전송으로 새 시도가 시작됐다면 이전 시도의 늦은 응답은 버린다.
      if (!_sends.isCurrent(tempId, attempt)) return;
      _sends.answered(tempId);
      if (_disposed || selectedChannel?.id != channelId) return;
      final confirmed = ack.message;
      if (confirmed != null) {
        messages = _merge(messages, [confirmed]);
      } else {
        fail(ack.error ?? '메시지 전송 실패');
      }
      notifyListeners();
    });
    _refreshTimer?.cancel();
    _refreshTimer = Timer(
      const Duration(milliseconds: 700),
      synchronizeMessages,
    );
  }

  /// 메시지를 합치고, 서버가 확정한 전송 건의 제한 시간 타이머를 정리한다.
  List<OchatMessage> _merge(
    List<OchatMessage> existing,
    List<OchatMessage> incoming,
  ) {
    _sends.confirm(confirmedTempIds(incoming));
    return mergeMessages(existing, incoming);
  }

  void _connectSocket() {
    final url = session.serverUrl;
    if (url == null || _socket != null) return;
    _socket = ChatSocket(
      serverUrl: url,
      cookie: session.api.cookie,
      listener: this,
    );
  }

  @override
  void onSocketConnected() {
    _announcedActiveChannel = null;
    final channel = selectedChannel;
    if (channel != null) _socket?.joinChannel(channel.id);
    refreshUnreadChannelCounts();
    synchronizeMessages();
    setViewportAtLatest(_viewportAtLatest);
  }

  @override
  void onNewMessage(OchatMessage message) {
    if (message.channelId == selectedChannel?.id) {
      messages = _merge(messages, [_withProfile(message)]);
      notifyListeners();
    }
    refreshUnreadChannelCounts();
  }

  @override
  void onMessageChanged(OchatMessage message) {
    if (message.channelId != selectedChannel?.id) return;
    messages = _merge(messages, [message]);
    notifyListeners();
  }

  @override
  void onMessagesRead(String channelId) {
    final channel = selectedChannel;
    if (channel != null && channel.id == channelId) loadMessages(channel);
  }

  @override
  void onAiStreamStarted(String channelId, String messageId) {
    if (channelId != selectedChannel?.id) return;
    aiBusy = true;
    messages = _merge(messages, [
      OchatMessage(
        id: messageId,
        channelId: channelId,
        authorUsername: 'ai-assistant',
        authorDisplayName: 'AI 비서',
        content: '',
        createdAt: DateTime.now(),
      ),
    ]);
    notifyListeners();
  }

  @override
  void onAiStreamChunk(String messageId, String chunk) {
    messages = [
      for (final m in messages)
        m.id == messageId ? m.copyWith(content: m.content + chunk) : m,
    ];
    notifyListeners();
  }

  @override
  void onAiStreamEnded(String messageId, String? fullContent) {
    aiBusy = false;
    messages = [
      for (final m in messages)
        m.id == messageId ? m.copyWith(content: fullContent ?? m.content) : m,
    ];
    notifyListeners();
  }

  @override
  void onAiStreamCancelled() {
    aiBusy = false;
    notifyListeners();
  }

  @override
  void onAiError(String? message) {
    aiBusy = false;
    error = message;
    notifyListeners();
  }

  @override
  void onChannelsChanged() => refreshChannels();

  @override
  void onDmOpened() => refreshDirectChannels();

  /// 예약 시각이 된 일정을 화면에 알릴 때 부른다. 홈 화면이 등록한다.
  void Function(OchatSchedule schedule)? onScheduleAlertReceived;

  @override
  void onScheduleAlert(OchatSchedule schedule) =>
      onScheduleAlertReceived?.call(schedule);

  @override
  void onUnreadChanged() => refreshUnreadChannelCounts();

  @override
  void onOnlineUsers(Set<String> usernames) {
    onlineUsernames = usernames;
    notifyListeners();
  }

  @override
  Future<void> onProfileUpdated() async {
    await _refreshProfiles();
    messages = messages.map(_withProfile).toList();
    notifyListeners();
  }

  @override
  void onKicked() => session.logout();

  Future<void> loadOlder() async {
    final channel = selectedChannel;
    if (loadingOlder || !hasOlder || messages.isEmpty || channel == null) {
      return;
    }
    loadingOlder = true;
    notifyListeners();
    try {
      final page = await _messages.before(channel.id, messages.first.createdAt);
      if (selectedChannel?.id != channel.id) return;
      messages = _merge(messages, page.messages);
      hasOlder = page.hasMore;
    } catch (_) {
      error = '이전 메시지를 불러오지 못했습니다.';
    } finally {
      loadingOlder = false;
      notifyListeners();
    }
  }

  /// [newIndex]는 옮길 항목을 뺀 뒤의 목록 기준 위치다(onReorderItem과 같다).
  Future<void> reorderChannels(int oldIndex, int newIndex) async {
    final reordered = [...channels];
    final moved = reordered.removeAt(oldIndex);
    reordered.insert(newIndex, moved);
    await _messages.reorderChannels([for (final c in reordered) c.id]);
    channels = reordered;
    notifyListeners();
  }

  Future<void> editMessage(OchatMessage message, String content) async {
    await _messages.edit(message.id, content);
    final channel = selectedChannel;
    if (channel != null) await loadMessages(channel);
  }

  Future<void> deleteMessage(OchatMessage message) async {
    await _messages.delete(message.id);
    final channel = selectedChannel;
    if (channel != null) await loadMessages(channel);
  }

  @override
  void dispose() {
    _disposed = true;
    _refreshTimer?.cancel();
    _unreadRefreshTimer?.cancel();
    _socket?.dispose();
    _sends.dispose();
    onScheduleAlertReceived = null;
    super.dispose();
  }
}

extension IterableFirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
