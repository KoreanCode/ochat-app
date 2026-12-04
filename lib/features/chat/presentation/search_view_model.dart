import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/ochat_models.dart';
import '../../../core/presentation/session_guard.dart';
import '../../../core/session/ochat_session.dart';
import '../data/channel_repository.dart';
import 'channel_settings_view_model.dart';

final searchViewModelProvider = NotifierProvider.autoDispose
    .family<SearchViewModel, SearchState, OchatSession>(SearchViewModel.new);

class SearchState {
  const SearchState({
    this.items = const [],
    this.busy = false,
    this.channelOnly = false,
    this.error,
  });
  final List<OchatMessage> items;
  final bool busy;

  /// 현재 채널 안에서만 찾을지.
  final bool channelOnly;
  final String? error;

  SearchState copyWith({
    List<OchatMessage>? items,
    bool? busy,
    bool? channelOnly,
    String? error,
    bool clearError = false,
  }) => SearchState(
    items: items ?? this.items,
    busy: busy ?? this.busy,
    channelOnly: channelOnly ?? this.channelOnly,
    error: clearError ? null : error ?? this.error,
  );
}

class SearchViewModel
    extends AutoDisposeFamilyNotifier<SearchState, OchatSession>
    with SessionGuard<SearchState, OchatSession> {
  late ChannelRepository _channels;
  int _version = 0;

  @override
  OchatSession get session => arg;

  @override
  SearchState build(OchatSession arg) {
    _channels = ref.watch(channelRepositoryProvider(arg));
    bind();
    return const SearchState();
  }

  @override
  void reportError(String message) => state = state.copyWith(error: message);
  void clearError() => state = state.copyWith(clearError: true);
  void setChannelOnly(bool value) => state = state.copyWith(channelOnly: value);

  /// [currentChannelId]는 `channelOnly`가 켜져 있을 때만 쓴다.
  Future<void> search(String query, {String? currentChannelId}) async {
    final text = query.trim();
    if (text.isEmpty) return;
    final version = ++_version;
    state = state.copyWith(busy: true, clearError: true);
    await attempt(() async {
      final found = await _channels.search(
        text,
        channelId: state.channelOnly ? currentChannelId : null,
      );
      if (alive && version == _version) state = state.copyWith(items: found);
    });
    if (alive && version == _version) state = state.copyWith(busy: false);
  }

  /// 검색한 메시지 앞뒤 대화. 실패하면 null.
  Future<List<OchatMessage>?> contextOf(OchatMessage message) async {
    List<OchatMessage>? result;
    await attempt(() async {
      result = await _channels.context(message.channelId, message.id);
    });
    return result;
  }
}
