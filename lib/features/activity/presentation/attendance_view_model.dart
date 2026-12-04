import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/session/ochat_session.dart';
import '../../../core/session/session_api.dart';
import '../../../core/session/session_providers.dart';
import '../data/activity_repository.dart';
import '../domain/activity_models.dart';

final attendanceRepositoryProvider = Provider.autoDispose
    .family<AttendanceRepository, OchatSession>((ref, session) {
      ref.watch(sessionIdentityProvider(session));
      return AttendanceRepository(SessionApi(session));
    });

final attendanceViewModelProvider = NotifierProvider.autoDispose
    .family<AttendanceViewModel, AttendanceState, OchatSession>(
      AttendanceViewModel.new,
    );

class AttendanceState {
  const AttendanceState({
    required this.month,
    this.today,
    this.records = const [],
    this.everyone = false,
    this.loading = true,
    this.busy = false,
    this.error,
  });
  final DateTime month;
  final AttendanceRecord? today;
  final List<AttendanceRecord> records;

  /// 관리자용 전체 직원 보기.
  final bool everyone;
  final bool loading;
  final bool busy;
  final String? error;

  bool get canClockIn => !busy && today?.clockIn == null;
  bool get canClockOut =>
      !busy && today?.clockIn != null && today?.clockOut == null;

  AttendanceState copyWith({
    DateTime? month,
    AttendanceRecord? today,
    bool clearToday = false,
    List<AttendanceRecord>? records,
    bool? everyone,
    bool? loading,
    bool? busy,
    String? error,
    bool clearError = false,
  }) => AttendanceState(
    month: month ?? this.month,
    today: clearToday ? null : today ?? this.today,
    records: records ?? this.records,
    everyone: everyone ?? this.everyone,
    loading: loading ?? this.loading,
    busy: busy ?? this.busy,
    error: clearError ? null : error ?? this.error,
  );
}

class AttendanceViewModel
    extends AutoDisposeFamilyNotifier<AttendanceState, OchatSession> {
  late AttendanceRepository _repository;
  bool _alive = false;
  int _loadVersion = 0;

  @override
  AttendanceState build(OchatSession session) {
    _repository = ref.watch(attendanceRepositoryProvider(session));
    _alive = true;
    ref.onDispose(() => _alive = false);
    scheduleMicrotask(() {
      if (_alive) unawaited(refresh());
    });
    return AttendanceState(month: DateTime.now());
  }

  bool get isAdmin => const ['master', 'sub-master'].contains(arg.user?.role);
  void clearError() => state = state.copyWith(clearError: true);

  Future<void> shiftMonth(int delta) {
    state = state.copyWith(
      month: DateTime(state.month.year, state.month.month + delta),
    );
    return refresh();
  }

  Future<void> showEveryone(bool value) {
    state = state.copyWith(everyone: value);
    return refresh();
  }

  Future<void> refresh() async {
    final version = ++_loadVersion;
    final month = state.month;
    final everyone = state.everyone;
    try {
      final today = await _repository.today();
      final records = await _repository.month(month, everyone: everyone);
      // 달이나 보기 범위를 바꾼 뒤 늦게 온 응답은 버린다.
      if (_alive && version == _loadVersion) {
        state = state.copyWith(
          today: today,
          clearToday: today == null,
          records: List.unmodifiable(records),
        );
      }
    } catch (error) {
      if (!_alive || version != _loadVersion) return;
      final message = await failureMessage(arg, error);
      if (_alive && message != null) state = state.copyWith(error: message);
    } finally {
      if (_alive && version == _loadVersion) {
        state = state.copyWith(loading: false);
      }
    }
  }

  Future<void> clockIn() => _clock(_repository.clockIn);
  Future<void> clockOut() => _clock(_repository.clockOut);

  Future<void> _clock(Future<void> Function() action) async {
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
