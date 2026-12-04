import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/ochat_models.dart';
import '../../../core/session/ochat_session.dart';
import '../../../core/session/session_api.dart';
import '../../../core/session/session_providers.dart';
import '../data/admin_repository.dart';
import '../domain/admin_models.dart';

final adminRepositoryProvider = Provider.autoDispose
    .family<AdminRepository, OchatSession>((ref, session) {
      ref.watch(sessionIdentityProvider(session));
      return AdminRepository(SessionApi(session));
    });

final adminViewModelProvider = NotifierProvider.autoDispose
    .family<AdminViewModel, AdminState, OchatSession>(AdminViewModel.new);

class AdminState {
  const AdminState({
    this.users = const [],
    this.logs = const [],
    this.channels = const [],
    this.storage = const StorageSnapshot(),
    this.storageUser = '',
    this.busy = true,
    this.error,
  });
  final List<OchatUser> users;
  final List<AuditLogEntry> logs;
  final List<OchatChannel> channels;
  final StorageSnapshot storage;

  /// 저장공간을 볼 사용자. 비어 있으면 서버 전체.
  final String storageUser;
  final bool busy;
  final String? error;

  AdminState copyWith({
    List<OchatUser>? users,
    List<AuditLogEntry>? logs,
    List<OchatChannel>? channels,
    StorageSnapshot? storage,
    String? storageUser,
    bool? busy,
    String? error,
    bool clearError = false,
  }) => AdminState(
    users: users ?? this.users,
    logs: logs ?? this.logs,
    channels: channels ?? this.channels,
    storage: storage ?? this.storage,
    storageUser: storageUser ?? this.storageUser,
    busy: busy ?? this.busy,
    error: clearError ? null : error ?? this.error,
  );
}

class AdminViewModel
    extends AutoDisposeFamilyNotifier<AdminState, OchatSession> {
  late AdminRepository _repository;
  bool _alive = false;
  int _loadVersion = 0;

  @override
  AdminState build(OchatSession session) {
    _repository = ref.watch(adminRepositoryProvider(session));
    _alive = true;
    ref.onDispose(() => _alive = false);
    scheduleMicrotask(() {
      if (_alive) unawaited(refresh());
    });
    return const AdminState();
  }

  void clearError() => state = state.copyWith(clearError: true);

  Future<void> refresh() async {
    final version = ++_loadVersion;
    state = state.copyWith(busy: true, clearError: true);
    try {
      final users = await _repository.users();
      final logs = await _repository.auditLogs();
      final channels = await _repository.channels();
      final storage = await _repository.storage(state.storageUser);
      if (_alive && version == _loadVersion) {
        state = state.copyWith(
          users: List.unmodifiable(users),
          logs: List.unmodifiable(logs),
          channels: List.unmodifiable(channels),
          storage: storage,
        );
      }
    } catch (error) {
      if (!_alive || version != _loadVersion) return;
      final message = await failureMessage(arg, error);
      if (_alive && message != null) state = state.copyWith(error: message);
    } finally {
      if (_alive && version == _loadVersion) {
        state = state.copyWith(busy: false);
      }
    }
  }

  Future<void> selectStorageUser(String username) {
    state = state.copyWith(storageUser: username);
    return refresh();
  }

  Future<void> createUser({
    required String username,
    required String displayName,
    required String password,
  }) => _mutate(
    () => _repository.createUser(
      username: username,
      displayName: displayName,
      password: password,
    ),
  );
  Future<void> resetPassword(OchatUser user, String newPassword) =>
      _mutate(() => _repository.resetPassword(user.username, newPassword));
  Future<void> changeRole(OchatUser user, String role) =>
      _mutate(() => _repository.changeRole(user.username, role));
  Future<void> kick(OchatUser user) =>
      _mutate(() => _repository.kick(user.username));
  Future<void> deleteUser(OchatUser user) =>
      _mutate(() => _repository.deleteUser(user.username));
  Future<void> deleteChannel(OchatChannel channel) =>
      _mutate(() => _repository.deleteChannel(channel.id));

  Future<void> _mutate(Future<void> Function() action) async {
    if (state.busy) return;
    state = state.copyWith(busy: true, clearError: true);
    try {
      await action();
    } catch (error) {
      if (!_alive) return;
      final message = await failureMessage(arg, error);
      if (_alive) state = state.copyWith(busy: false, error: message);
      return;
    }
    if (_alive) await refresh();
  }
}

final serverStatusRepositoryProvider = Provider.autoDispose
    .family<ServerStatusRepository, OchatSession>((ref, session) {
      ref.watch(sessionIdentityProvider(session));
      return ServerStatusRepository(SessionApi(session));
    });

final serverStatusViewModelProvider = NotifierProvider.autoDispose
    .family<ServerStatusViewModel, ServerStatusState, OchatSession>(
      ServerStatusViewModel.new,
    );

class ServerStatusState {
  const ServerStatusState({
    this.checks = const [],
    this.busy = true,
    this.error,
  });
  final List<ServerCheck> checks;
  final bool busy;
  final String? error;
}

class ServerStatusViewModel
    extends AutoDisposeFamilyNotifier<ServerStatusState, OchatSession> {
  late ServerStatusRepository _repository;
  bool _alive = false;

  @override
  ServerStatusState build(OchatSession session) {
    _repository = ref.watch(serverStatusRepositoryProvider(session));
    _alive = true;
    ref.onDispose(() => _alive = false);
    scheduleMicrotask(() {
      if (_alive) unawaited(refresh());
    });
    return const ServerStatusState();
  }

  void clearError() =>
      state = ServerStatusState(checks: state.checks, busy: state.busy);

  Future<void> refresh() async {
    state = ServerStatusState(checks: state.checks);
    final checks = await _repository.checks();
    if (_alive) state = ServerStatusState(checks: checks, busy: false);
  }

  Future<void> refreshAi() async {
    if (state.busy) return;
    state = ServerStatusState(checks: state.checks);
    try {
      await _repository.refreshAi();
    } catch (error) {
      if (!_alive) return;
      final message = await failureMessage(arg, error);
      if (_alive) {
        state = ServerStatusState(
          checks: state.checks,
          busy: false,
          error: message,
        );
      }
      return;
    }
    if (_alive) await refresh();
  }
}
