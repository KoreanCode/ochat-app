import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/session/ochat_session.dart';
import '../../../core/session/session_api.dart';
import '../../../core/session/session_providers.dart';
import '../data/activity_repository.dart';
import '../domain/activity_models.dart';

final notificationRepositoryProvider = Provider.autoDispose
    .family<NotificationRepository, OchatSession>((ref, session) {
      ref.watch(sessionIdentityProvider(session));
      return NotificationRepository(SessionApi(session));
    });

final notificationsViewModelProvider = NotifierProvider.autoDispose
    .family<NotificationsViewModel, NotificationsState, OchatSession>(
      NotificationsViewModel.new,
    );

class NotificationsState {
  const NotificationsState({
    this.items = const [],
    this.loading = true,
    this.busy = false,
    this.filter = 'all',
    this.error,
  });
  final List<OchatNotification> items;
  final bool loading;
  final bool busy;

  /// all, unread 또는 알림 type 값.
  final String filter;

  /// 한 번 보여 주고 지우는 오류 문구.
  final String? error;

  List<OchatNotification> get visible => items
      .where(
        (n) =>
            filter == 'all' ||
            (filter == 'unread' ? !n.isRead : n.type == filter),
      )
      .toList();

  NotificationsState copyWith({
    List<OchatNotification>? items,
    bool? loading,
    bool? busy,
    String? filter,
    String? error,
    bool clearError = false,
  }) => NotificationsState(
    items: items ?? this.items,
    loading: loading ?? this.loading,
    busy: busy ?? this.busy,
    filter: filter ?? this.filter,
    error: clearError ? null : error ?? this.error,
  );
}

class NotificationsViewModel
    extends AutoDisposeFamilyNotifier<NotificationsState, OchatSession> {
  static const pollInterval = Duration(seconds: 15);
  late NotificationRepository _repository;
  bool _alive = false;
  int _loadVersion = 0;

  @override
  NotificationsState build(OchatSession session) {
    _repository = ref.watch(notificationRepositoryProvider(session));
    _alive = true;
    final timer = Timer.periodic(pollInterval, (_) => refresh(silent: true));
    ref.onDispose(() {
      _alive = false;
      timer.cancel();
    });
    scheduleMicrotask(() {
      if (_alive) unawaited(refresh());
    });
    return const NotificationsState();
  }

  void filterBy(String value) => state = state.copyWith(filter: value);
  void clearError() => state = state.copyWith(clearError: true);

  /// [silent]이면 주기적 갱신이므로 실패해도 오류 문구를 띄우지 않는다.
  Future<void> refresh({bool silent = false}) async {
    final version = ++_loadVersion;
    try {
      final items = await _repository.list();
      if (_alive && version == _loadVersion) {
        state = state.copyWith(items: List.unmodifiable(items));
      }
    } catch (error) {
      if (!_alive || version != _loadVersion) return;
      final message = await failureMessage(arg, error);
      if (_alive && !silent && message != null) {
        state = state.copyWith(error: message);
      }
    } finally {
      if (_alive && state.loading) state = state.copyWith(loading: false);
    }
  }

  Future<void> markRead(OchatNotification item) =>
      _mutate(() => _repository.markRead(item.id));
  Future<void> markAllRead() => _mutate(_repository.markAllRead);
  Future<void> delete(OchatNotification item) =>
      _mutate(() => _repository.delete(item.id));
  Future<void> deleteAll() => _mutate(_repository.deleteAll);

  Future<void> _mutate(Future<void> Function() action) async {
    if (state.busy) return;
    state = state.copyWith(busy: true, clearError: true);
    try {
      await action();
      if (_alive) await refresh();
    } catch (error) {
      if (!_alive) return;
      final message = await failureMessage(arg, error);
      if (_alive && message != null) state = state.copyWith(error: message);
    } finally {
      if (_alive) state = state.copyWith(busy: false);
    }
  }
}
