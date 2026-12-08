import 'dart:async';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/ochat_api.dart';
import '../../../core/models/ochat_models.dart';
import '../../../core/presentation/session_guard.dart';
import '../../../core/session/ochat_session.dart';
import '../data/chat_socket.dart';
import '../data/message_repository.dart';
import '../domain/message_merge.dart';
import '../domain/send_tracker.dart';
import 'channel_directory_view_model.dart';

final chatViewModelProvider = NotifierProvider.autoDispose
    .family<ChatViewModel, ChatState, OchatSession>(ChatViewModel.new);

/// 보고 있는 채널의 화면 상태.
class ChatState {
  const ChatState({
    this.selectedChannel,
    this.messages = const [],
    this.loadingChannels = false,
    this.loadingMessages = false,
    this.loadingOlder = false,
    this.hasOlder = true,
    this.preparingEntry = false,
    this.error,
    this.entryRevision = 0,
    this.entryUnreadMessageId,
    this.entryTargetMessageId,
    this.draftAttachments = const [],
    this.uploadingAttachments = false,
    this.aiBusy = false,
    this.replyingTo,
    this.scheduleAlert,
  });
  final OchatChannel? selectedChannel;
  final List<OchatMessage> messages;
  final bool loadingChannels;
  final bool loadingMessages;
  final bool loadingOlder;
  final bool hasOlder;

  /// 채널에 들어가면서 안 읽은 위치를 계산하는 중이다.
  final bool preparingEntry;
  final String? error;

  /// 채널 진입이나 이동마다 올라간다. 늦게 도착한 응답을 버리는 데 쓴다.
  final int entryRevision;

  /// 진입할 때 처음 보여 줄 안 읽은 메시지.
  final String? entryUnreadMessageId;

  /// 검색 등에서 찾아 들어온 메시지.
  final String? entryTargetMessageId;
  final List<OchatAttachment> draftAttachments;
  final bool uploadingAttachments;
  final bool aiBusy;
  final OchatMessage? replyingTo;

  /// 방금 도착한 일정 알림. HomeShell이 ref.listen으로 받는다.
  final OchatSchedule? scheduleAlert;

  ChatState copyWith({
    OchatChannel? selectedChannel,
    List<OchatMessage>? messages,
    bool? loadingChannels,
    bool? loadingMessages,
    bool? loadingOlder,
    bool? hasOlder,
    bool? preparingEntry,
    String? error,
    int? entryRevision,
    String? entryUnreadMessageId,
    String? entryTargetMessageId,
    List<OchatAttachment>? draftAttachments,
    bool? uploadingAttachments,
    bool? aiBusy,
    OchatMessage? replyingTo,
    OchatSchedule? scheduleAlert,
    bool clearSelectedChannel = false,
    bool clearError = false,
    bool clearEntryUnread = false,
    bool clearEntryTarget = false,
    bool clearReplyingTo = false,
  }) => ChatState(
    selectedChannel: clearSelectedChannel
        ? null
        : selectedChannel ?? this.selectedChannel,
    messages: messages ?? this.messages,
    loadingChannels: loadingChannels ?? this.loadingChannels,
    loadingMessages: loadingMessages ?? this.loadingMessages,
    loadingOlder: loadingOlder ?? this.loadingOlder,
    hasOlder: hasOlder ?? this.hasOlder,
    preparingEntry: preparingEntry ?? this.preparingEntry,
    error: clearError ? null : error ?? this.error,
    entryRevision: entryRevision ?? this.entryRevision,
    entryUnreadMessageId: clearEntryUnread
        ? null
        : entryUnreadMessageId ?? this.entryUnreadMessageId,
    entryTargetMessageId: clearEntryTarget
        ? null
        : entryTargetMessageId ?? this.entryTargetMessageId,
    draftAttachments: draftAttachments ?? this.draftAttachments,
    uploadingAttachments: uploadingAttachments ?? this.uploadingAttachments,
    aiBusy: aiBusy ?? this.aiBusy,
    replyingTo: clearReplyingTo ? null : replyingTo ?? this.replyingTo,
    scheduleAlert: scheduleAlert ?? this.scheduleAlert,
  );
}

/// 보고 있는 채널의 상태(메시지, 읽음, 전송)를 소유한다.
///
/// 채널과 사용자 목록은 [ChannelDirectoryViewModel]이, 실시간 이벤트는
/// [ChatSocket]이, 서버 조회는 [MessageRepository]가 맡고 이 클래스는 그
/// 결과를 화면 상태로 합친다.
class ChatViewModel extends AutoDisposeFamilyNotifier<ChatState, OchatSession>
    with SessionGuard<ChatState, OchatSession>
    implements ChatSocketListener {
  late MessageRepository _messages;
  late ChannelDirectoryViewModel _directory;
  late ChatSocketFactory _socketFactory;
  ChatSocket? _socket;
  Timer? _refreshTimer;
  Timer? _unreadRefreshTimer;
  bool _viewportAtLatest = false;
  bool _appActive = true;
  // 아래 넷은 build마다 새로 만든다. await 중에 build가 다시 돌아도 이전
  // 호출은 자기가 시작한 때의 것을 고치도록 지역 변수로 잡아 쓴다.
  Map<String, String> _readCursors = {};
  Set<String> _readsInFlight = {};
  Set<int> _syncRevisions = {};
  late SendTracker _sends;
  String? _announcedActiveChannel;

  /// build마다 새로 만든다. Notifier는 build가 다시 돌아도 같은 객체라
  /// [alive]가 다시 true가 되고 상태의 진입 번호도 0부터 다시 센다. 비동기
  /// 메서드는 시작할 때 이 값을 잡아 두고, await 뒤에는 [_current]로 그
  /// 사이 build가 다시 돌지 않았는지 확인한다.
  Object _build = Object();

  /// [token]을 잡은 뒤로 폐기되지도, build가 다시 돌지도 않았다.
  bool _current(Object token) => alive && identical(token, _build);

  @override
  OchatSession get session => arg;

  @override
  ChatState build(OchatSession arg) {
    _messages = ref.watch(messageRepositoryProvider(arg));
    _directory = ref.watch(channelDirectoryProvider(arg).notifier);
    _socketFactory = ref.watch(chatSocketFactoryProvider);
    _socket = null;
    _refreshTimer = null;
    _unreadRefreshTimer = null;
    _viewportAtLatest = false;
    _appActive = true;
    _readCursors = {};
    _readsInFlight = {};
    _syncRevisions = {};
    _sends = SendTracker();
    _announcedActiveChannel = null;
    _build = Object();
    bind();
    ref.onDispose(() {
      _refreshTimer?.cancel();
      _unreadRefreshTimer?.cancel();
      _socket?.dispose();
      _socket = null;
      _sends.dispose();
    });
    // 목록 쪽 조회 실패도 채팅 오류로 보인다. 같은 문구의 다음 실패도
    // 전달되도록 받은 즉시 목록 쪽 오류를 지운다.
    ref.listen(channelDirectoryProvider(arg).select((s) => s.error), (
      _,
      message,
    ) {
      if (message == null) return;
      _emit((s) => s.copyWith(error: message));
      _directory.clearError();
    });
    return const ChatState();
  }

  /// 폐기된 뒤에는 상태를 읽지도 쓰지도 않는다.
  void _emit(ChatState Function(ChatState) change) {
    if (alive) state = change(state);
  }

  ChannelDirectoryState get _directoryState =>
      ref.read(channelDirectoryProvider(arg));

  @override
  void reportError(String message) => _emit((s) => s.copyWith(error: message));

  void clearError() => _emit((s) => s.copyWith(clearError: true));

  /// 테스트에서 시작 상태를 넣는다.
  @visibleForTesting
  void seed(ChatState value) => _emit((_) => value);

  void removeDraftAttachment(OchatAttachment file) => _emit(
    (s) => s.copyWith(
      draftAttachments: s.draftAttachments.where((a) => a != file).toList(),
    ),
  );

  void setViewportAtLatest(bool value) {
    if (!alive) return;
    _viewportAtLatest = value;
    final active = value && _appActive ? state.selectedChannel?.id : null;
    if (_announcedActiveChannel != active) {
      _announcedActiveChannel = active;
      _socket?.setActiveChannel(active);
    }
    if (value) markVisibleMessagesRead();
  }

  void setAppActive(bool value) {
    if (!alive) return;
    _appActive = value;
    setViewportAtLatest(_viewportAtLatest);
    if (value) synchronizeMessages();
  }

  Future<void> markVisibleMessagesRead() async {
    if (!alive) return;
    final channel = state.selectedChannel;
    if (_appActive &&
        _viewportAtLatest &&
        !state.preparingEntry &&
        channel != null) {
      try {
        await _markSelectedChannelRead(channel);
      } catch (_) {
        // Leave unread counts intact; a later visible update can retry.
      }
    }
  }

  Future<void> synchronizeMessages() async {
    if (!alive) return;
    final token = _build;
    final channel = state.selectedChannel;
    final url = session.serverUrl;
    final revision = state.entryRevision;
    if (url == null || channel == null || state.preparingEntry) return;
    final confirmed = state.messages.where((m) => !m.isLocal);
    if (confirmed.isEmpty) {
      await loadMessages(channel);
      return;
    }
    final syncRevisions = _syncRevisions;
    if (!syncRevisions.add(revision)) return;
    var cursor = confirmed.last.createdAt;
    try {
      while (_current(token) &&
          state.selectedChannel?.id == channel.id &&
          revision == state.entryRevision) {
        final page = await _messages.after(channel.id, cursor);
        if (!_current(token) ||
            revision != state.entryRevision ||
            state.selectedChannel?.id != channel.id) {
          return;
        }
        final incoming = page.messages.map(_withProfile).toList();
        _emit((s) => s.copyWith(messages: _merge(s.messages, incoming)));
        if (incoming.isEmpty || !page.hasMore) break;
        final next = incoming.last.createdAt;
        if (next.isAtSameMomentAs(cursor)) break;
        cursor = next;
      }
      await _directory.refreshUnread();
    } on ApiUnauthorizedException {
      await session.logout();
    } catch (_) {
      if (_current(token)) {
        _emit((s) => s.copyWith(error: '메시지 동기화에 실패했습니다. 다시 연결해주세요.'));
      }
    } finally {
      syncRevisions.remove(revision);
    }
  }

  void replyTo(OchatMessage? message) => _emit(
    (s) => s.copyWith(replyingTo: message, clearReplyingTo: message == null),
  );

  bool get connected => _socket?.connected == true;

  Future<void> start() async {
    if (!alive) return;
    final token = _build;
    _unreadRefreshTimer?.cancel();
    await _refreshProfiles();
    await _directory.refreshDirect();
    await _directory.refreshOnline();
    await refreshChannels();
    await _directory.refreshUnread();
    if (!_current(token)) return;
    // 겹친 start()가 먼저 만든 타이머가 남지 않게 만들기 직전에 다시 끈다.
    _unreadRefreshTimer?.cancel();
    // 안 읽은 수가 그대로면 목록 상태가 바뀌지 않아 화면이 읽음 처리를 다시
    // 부르지 않는다. 실패한 읽음 처리를 여기서 다시 시도한다.
    _unreadRefreshTimer = Timer.periodic(const Duration(seconds: 10), (
      _,
    ) async {
      await _directory.refreshUnread();
      if (_current(token)) markVisibleMessagesRead();
    });
    _connectSocket();
  }

  Future<void> selectDirectChannel(OchatDmChannel channel) => selectChannel(
    OchatChannel(
      id: channel.id,
      name: channel.otherDisplayName,
      displayName: channel.otherDisplayName,
    ),
  );

  /// 채널 목록을 다시 받고, 보던 채널이 없어졌으면 목록으로 돌아간다.
  Future<void> refreshChannels() async {
    if (!alive) return;
    final token = _build;
    if (session.serverUrl == null) return;
    _emit((s) => s.copyWith(loadingChannels: true, clearError: true));
    if (await _directory.refreshChannels()) {
      if (!_current(token)) return;
      final previous = state.selectedChannel;
      final currentId = previous?.id;
      final directory = _directoryState;
      final selected =
          directory.channel(currentId) ??
          (directory.hasDirect(currentId) ? previous : null);
      _emit(
        (s) => s.copyWith(
          selectedChannel: selected,
          clearSelectedChannel: selected == null,
          messages: selected?.id != currentId ? const [] : null,
        ),
      );
      if (selected != null) {
        _socket?.joinChannel(selected.id);
        await loadMessages(selected);
      }
    }
    if (_current(token)) _emit((s) => s.copyWith(loadingChannels: false));
  }

  Future<void> selectChannel(OchatChannel channel) async {
    if (!alive) return;
    final token = _build;
    if (state.selectedChannel?.id == channel.id) {
      if (state.preparingEntry) {
        _emit((s) => s.copyWith(clearEntryTarget: true));
        return;
      }
      _emit(
        (s) => s.copyWith(
          clearEntryTarget: true,
          entryRevision: s.entryRevision + 1,
          clearEntryUnread: true,
        ),
      );
      return;
    }
    final revision = state.entryRevision + 1;
    _viewportAtLatest = false;
    _emit(
      (s) => s.copyWith(
        clearEntryTarget: true,
        entryRevision: revision,
        draftAttachments: const [],
        clearEntryUnread: true,
        selectedChannel: channel,
        preparingEntry: true,
        messages: const [],
        clearReplyingTo: true,
        hasOlder: true,
      ),
    );
    // Capture the server's current count before active-channel/read events
    // clear it. The entry anchor must survive subsequent read acknowledgments.
    await _directory.refreshUnread();
    if (!_current(token) ||
        revision != state.entryRevision ||
        state.selectedChannel?.id != channel.id) {
      return;
    }
    final unread = _directoryState.unreadCounts[channel.id] ?? 0;
    _socket?.joinChannel(channel.id);
    _socket?.setActiveChannel(null);
    await loadMessages(channel);
    if (!_current(token) ||
        revision != state.entryRevision ||
        state.selectedChannel?.id != channel.id) {
      return;
    }
    bool eligible(OchatMessage m) =>
        m.type == 'user' &&
        m.authorUsername != session.user?.username &&
        !m.isDeleted;
    while (unread > state.messages.where(eligible).length &&
        state.hasOlder &&
        state.error == null) {
      final count = state.messages.length;
      await loadOlder();
      if (!_current(token) ||
          revision != state.entryRevision ||
          state.selectedChannel?.id != channel.id) {
        return;
      }
      if (state.messages.length == count) break;
    }
    final candidates = state.messages.where(eligible).toList();
    String? entryUnreadMessageId;
    if (unread > 0 && candidates.isNotEmpty) {
      entryUnreadMessageId =
          candidates[(candidates.length - unread).clamp(
                0,
                candidates.length - 1,
              )]
              .id;
    }
    _emit(
      (s) => s.copyWith(
        entryUnreadMessageId: entryUnreadMessageId,
        preparingEntry: false,
      ),
    );
  }

  void showChannelList() {
    if (!alive) return;
    _viewportAtLatest = false;
    _socket?.setActiveChannel(null);
    _emit(
      (s) => s.copyWith(
        clearEntryTarget: true,
        entryRevision: s.entryRevision + 1,
        preparingEntry: false,
        clearSelectedChannel: true,
        messages: const [],
        clearError: true,
      ),
    );
  }

  Future<void> openMessageContext(OchatMessage target) async {
    if (!alive) return;
    final token = _build;
    final url = session.serverUrl;
    if (url == null) return;
    if (state.selectedChannel?.id != target.channelId) {
      await selectChannel(
        OchatChannel(
          id: target.channelId,
          name: _directoryState.channel(target.channelId)?.label ?? '채팅',
        ),
      );
      if (!_current(token)) return;
    }
    final revision = state.entryRevision;
    final around = await _messages.context(target.channelId, target.id);
    if (!_current(token) ||
        state.entryRevision != revision ||
        state.selectedChannel?.id != target.channelId) {
      return;
    }
    final merged = _merge(state.messages, around.map(_withProfile).toList());
    if (merged.any((m) => m.id == target.id)) {
      _viewportAtLatest = false;
      _emit(
        (s) => s.copyWith(
          messages: merged,
          entryTargetMessageId: target.id,
          entryRevision: s.entryRevision + 1,
        ),
      );
    } else {
      _emit((s) => s.copyWith(messages: merged));
    }
  }

  Future<void> _markSelectedChannelRead(OchatChannel channel) async {
    final token = _build;
    final url = session.serverUrl;
    final lastMessageId =
        state.messages.where((m) => !m.isLocal).lastOrNull?.id ?? '';
    if (url == null || lastMessageId.isEmpty) return;
    final readCursors = _readCursors;
    final readsInFlight = _readsInFlight;
    if (readCursors[channel.id] == lastMessageId ||
        readsInFlight.contains(channel.id)) {
      return;
    }
    readsInFlight.add(channel.id);
    try {
      await _messages.markRead(channel.id, lastMessageId);
      if (!_current(token)) return;
      readCursors[channel.id] = lastMessageId;
      if (state.selectedChannel?.id == channel.id &&
          state.messages.lastOrNull?.id == lastMessageId) {
        _directory.clearUnread(channel.id);
      }
    } finally {
      readsInFlight.remove(channel.id);
    }
  }

  Future<void> loadMessages(OchatChannel channel) async {
    if (!alive) return;
    final token = _build;
    final url = session.serverUrl;
    if (url == null) return;
    _emit((s) => s.copyWith(loadingMessages: true, clearError: true));
    try {
      final recent = await _messages.recent(channel.id);
      if (!_current(token)) return;
      final result = recent.map(_withProfile).toList();
      if (state.selectedChannel?.id == channel.id) {
        _emit((s) => s.copyWith(messages: _merge(s.messages, result)));
      }
    } on ApiUnauthorizedException {
      await session.logout();
    } on ApiException catch (exception) {
      if (_current(token)) _emit((s) => s.copyWith(error: exception.message));
    } finally {
      if (_current(token)) {
        _emit(
          (s) => s.copyWith(
            loadingMessages: s.selectedChannel?.id == channel.id ? false : null,
          ),
        );
      }
    }
  }

  Future<void> openDirectMessage(OchatUser user) async {
    final token = _build;
    if (user.username == session.user?.username) return;
    final channelId = await _directory.openDirect(user.username);
    if (!_current(token) || channelId == null) return;
    await selectChannel(
      OchatChannel(
        id: channelId,
        name: user.displayName,
        displayName: user.displayName,
      ),
    );
  }

  Future<bool> createChannel(String name, {bool isPrivate = false}) async {
    final token = _build;
    if (name.trim().isEmpty) return false;
    final created = await _directory.create(name, isPrivate: isPrivate);
    if (!_current(token) || created == null) return false;
    await selectChannel(created);
    return true;
  }

  bool get canCreateChannels {
    final role = session.user?.role;
    return role == 'master' || role == 'sub-master';
  }

  Future<void> _refreshProfiles() async {
    await _directory.refreshUsers();
  }

  OchatMessage _withProfile(OchatMessage message) => message.copyWith(
    authorAvatar:
        _directoryState.avatarOf(message.authorUsername) ??
        message.authorAvatar,
  );

  Future<void> attachFiles() async {
    if (!alive) return;
    final token = _build;
    final channel = state.selectedChannel;
    final url = session.serverUrl;
    if (channel == null || url == null || state.uploadingAttachments) return;
    final revision = state.entryRevision;
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    if (!_current(token) || revision != state.entryRevision) return;
    _emit((s) => s.copyWith(uploadingAttachments: true));
    try {
      if (result.files.length > maxAttachmentsPerMessage) {
        _emit(
          (s) => s.copyWith(
            error:
                '파일은 한 번에 $maxAttachmentsPerMessage개까지 첨부할 수 있습니다. 앞의 $maxAttachmentsPerMessage개만 첨부합니다.',
          ),
        );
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
      final attachments = await _messages.upload(files);
      if (_current(token) &&
          revision == state.entryRevision &&
          state.selectedChannel?.id == channel.id) {
        _emit(
          (s) => s.copyWith(
            draftAttachments: [...s.draftAttachments, ...attachments],
          ),
        );
      }
    } on ApiException catch (exception) {
      if (_current(token)) _emit((s) => s.copyWith(error: exception.message));
    } catch (_) {
      if (_current(token)) {
        _emit((s) => s.copyWith(error: '파일을 첨부하지 못했습니다.'));
      }
    } finally {
      if (_current(token)) {
        _emit((s) => s.copyWith(uploadingAttachments: false));
      }
    }
  }

  bool send(String content, {List<OchatAttachment> attachments = const []}) {
    if (!alive) return false;
    if (state.uploadingAttachments) return false;
    if (attachments.isEmpty) attachments = state.draftAttachments;
    if (!connected) {
      _emit((s) => s.copyWith(error: '서버 연결 후 다시 전송해주세요.'));
      return false;
    }
    final channel = state.selectedChannel;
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
      parentMessageId: state.replyingTo?.id,
    );
    _emit(
      (s) => s.copyWith(
        messages: [...s.messages, optimistic],
        draftAttachments: const [],
        clearReplyingTo: true,
      ),
    );
    _transmit(optimistic);
    return true;
  }

  bool retryMessage(OchatMessage message) {
    if (!alive) return false;
    if (!connected ||
        message.channelId != state.selectedChannel?.id ||
        message.authorUsername != session.user?.username ||
        !message.sendFailed ||
        message.clientTempId == null) {
      return false;
    }
    _emit(
      (s) => s.copyWith(
        clearError: true,
        messages: s.messages
            .map(
              (m) => m.id == message.id
                  ? m.copyWith(isPending: true, sendFailed: false)
                  : m,
            )
            .toList(),
      ),
    );
    _transmit(message);
    return true;
  }

  void _transmit(OchatMessage message) {
    // 응답과 제한 시간은 나중에 오므로 지금의 build와 전송 기록을 잡아 둔다.
    final token = _build;
    final sends = _sends;
    final tempId = message.clientTempId!;
    final channelId = message.channelId;
    void fail(String reason) {
      if (!_current(token) || state.selectedChannel?.id != channelId) return;
      if (!state.messages.any((m) => m.clientTempId == tempId && m.isPending)) {
        return;
      }
      _emit(
        (s) => s.copyWith(
          error: reason,
          messages: s.messages
              .map(
                (m) => m.clientTempId == tempId
                    ? m.copyWith(isPending: false, sendFailed: true)
                    : m,
              )
              .toList(),
        ),
      );
    }

    final attempt = sends.begin(
      tempId,
      () => fail('전송 확인 시간이 초과됐습니다. 메시지를 길게 눌러 재전송해주세요.'),
    );
    _socket?.sendMessage(message, (ack) {
      // 재전송으로 새 시도가 시작됐다면 이전 시도의 늦은 응답은 버린다.
      if (!sends.isCurrent(tempId, attempt)) return;
      sends.answered(tempId);
      if (!_current(token) || state.selectedChannel?.id != channelId) return;
      final confirmed = ack.message;
      if (confirmed != null) {
        _emit((s) => s.copyWith(messages: _merge(s.messages, [confirmed])));
      } else {
        fail(ack.error ?? '메시지 전송 실패');
      }
    });
    _refreshTimer?.cancel();
    _refreshTimer = Timer(const Duration(milliseconds: 700), () {
      if (_current(token)) synchronizeMessages();
    });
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
    _socket = _socketFactory(
      serverUrl: url,
      cookie: session.api.cookie,
      listener: this,
    );
  }

  @override
  void onSocketConnected() {
    if (!alive) return;
    _announcedActiveChannel = null;
    final channel = state.selectedChannel;
    if (channel != null) _socket?.joinChannel(channel.id);
    _directory.refreshUnread();
    synchronizeMessages();
    setViewportAtLatest(_viewportAtLatest);
  }

  @override
  void onNewMessage(OchatMessage message) {
    if (!alive) return;
    if (message.channelId == state.selectedChannel?.id) {
      _emit(
        (s) =>
            s.copyWith(messages: _merge(s.messages, [_withProfile(message)])),
      );
    }
    _directory.refreshUnread();
  }

  @override
  void onMessageChanged(OchatMessage message) {
    if (!alive) return;
    if (message.channelId != state.selectedChannel?.id) return;
    _emit((s) => s.copyWith(messages: _merge(s.messages, [message])));
  }

  @override
  void onMessagesRead(String channelId) {
    if (!alive) return;
    final channel = state.selectedChannel;
    if (channel != null && channel.id == channelId) loadMessages(channel);
  }

  @override
  void onAiStreamStarted(String channelId, String messageId) {
    if (!alive) return;
    if (channelId != state.selectedChannel?.id) return;
    _emit(
      (s) => s.copyWith(
        aiBusy: true,
        messages: _merge(s.messages, [
          OchatMessage(
            id: messageId,
            channelId: channelId,
            authorUsername: 'ai-assistant',
            authorDisplayName: 'AI 비서',
            content: '',
            createdAt: DateTime.now(),
          ),
        ]),
      ),
    );
  }

  @override
  void onAiStreamChunk(String messageId, String chunk) {
    if (!alive) return;
    _emit(
      (s) => s.copyWith(
        messages: [
          for (final m in s.messages)
            m.id == messageId ? m.copyWith(content: m.content + chunk) : m,
        ],
      ),
    );
  }

  @override
  void onAiStreamEnded(String messageId, String? fullContent) {
    if (!alive) return;
    _emit(
      (s) => s.copyWith(
        aiBusy: false,
        messages: [
          for (final m in s.messages)
            m.id == messageId
                ? m.copyWith(content: fullContent ?? m.content)
                : m,
        ],
      ),
    );
  }

  @override
  void onAiStreamCancelled() {
    if (!alive) return;
    _emit((s) => s.copyWith(aiBusy: false));
  }

  @override
  void onAiError(String? message) {
    if (!alive) return;
    _emit(
      (s) => s.copyWith(
        aiBusy: false,
        error: message,
        clearError: message == null,
      ),
    );
  }

  @override
  void onChannelsChanged() {
    if (!alive) return;
    refreshChannels();
  }

  @override
  void onDmOpened() {
    if (!alive) return;
    _directory.refreshDirect();
  }

  /// 예약 시각이 된 일정을 상태에 넣는다. 홈 화면이 받아서 알린다.
  @override
  void onScheduleAlert(OchatSchedule schedule) {
    if (!alive) return;
    _emit((s) => s.copyWith(scheduleAlert: schedule));
  }

  @override
  void onUnreadChanged() {
    if (!alive) return;
    _directory.refreshUnread();
  }

  @override
  void onOnlineUsers(Set<String> usernames) {
    if (!alive) return;
    _directory.setOnline(usernames);
  }

  @override
  Future<void> onProfileUpdated() async {
    if (!alive) return;
    final token = _build;
    await _refreshProfiles();
    if (!_current(token)) return;
    _emit((s) => s.copyWith(messages: s.messages.map(_withProfile).toList()));
  }

  @override
  void onKicked() {
    if (!alive) return;
    session.logout();
  }

  Future<void> loadOlder() async {
    if (!alive) return;
    final token = _build;
    final channel = state.selectedChannel;
    if (state.loadingOlder ||
        !state.hasOlder ||
        state.messages.isEmpty ||
        channel == null) {
      return;
    }
    _emit((s) => s.copyWith(loadingOlder: true));
    try {
      final page = await _messages.before(
        channel.id,
        state.messages.first.createdAt,
      );
      if (!_current(token) || state.selectedChannel?.id != channel.id) return;
      _emit(
        (s) => s.copyWith(
          messages: _merge(s.messages, page.messages),
          hasOlder: page.hasMore,
        ),
      );
    } catch (_) {
      if (_current(token)) {
        _emit((s) => s.copyWith(error: '이전 메시지를 불러오지 못했습니다.'));
      }
    } finally {
      if (_current(token)) _emit((s) => s.copyWith(loadingOlder: false));
    }
  }

  Future<void> editMessage(OchatMessage message, String content) async {
    final token = _build;
    await _messages.edit(message.id, content);
    if (!_current(token)) return;
    final channel = state.selectedChannel;
    if (channel != null) await loadMessages(channel);
  }

  Future<void> deleteMessage(OchatMessage message) async {
    final token = _build;
    await _messages.delete(message.id);
    if (!_current(token)) return;
    final channel = state.selectedChannel;
    if (channel != null) await loadMessages(channel);
  }
}
