import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/ochat_models.dart';
import '../../../core/presentation/session_guard.dart';
import '../../../core/session/ochat_session.dart';
import '../../../core/session/session_api.dart';
import '../../../core/session/session_providers.dart';
import '../data/schedule_repository.dart';

final scheduleRepositoryProvider = Provider.autoDispose
    .family<ScheduleRepository, OchatSession>((ref, session) {
      ref.watch(sessionIdentityProvider(session));
      return ScheduleRepository(SessionApi(session));
    });

final scheduleViewModelProvider = NotifierProvider.autoDispose
    .family<ScheduleViewModel, ScheduleState, OchatSession>(
      ScheduleViewModel.new,
    );

enum ScheduleMode { month, week, day }

/// 끝 시각이 없는 일정은 30분으로 본다.
DateTime scheduleEnd(OchatSchedule item) =>
    item.endAt ?? item.scheduledAt.add(const Duration(minutes: 30));

DateTime dayOf(DateTime value) => DateTime(value.year, value.month, value.day);

class ScheduleState {
  ScheduleState({
    this.items = const [],
    this.loading = true,
    DateTime? selected,
    this.mode = ScheduleMode.day,
    this.error,
  }) : selected = selected ?? DateTime.now();
  final List<OchatSchedule> items;
  final bool loading;

  /// 보고 있는 날짜.
  final DateTime selected;
  final ScheduleMode mode;
  final String? error;

  /// 그날 시작하는 일정(월 보기 칸에 쓴다).
  List<OchatSchedule> startingOn(DateTime day) =>
      items.where((i) => dayOf(i.scheduledAt) == day).toList();

  /// 그날과 겹치는 일정(자정을 넘는 일정 포함), 시작 순서.
  List<OchatSchedule> overlapping(DateTime day) {
    final end = day.add(const Duration(days: 1));
    return items
        .where(
          (i) => i.scheduledAt.isBefore(end) && scheduleEnd(i).isAfter(day),
        )
        .toList();
  }

  ScheduleState copyWith({
    List<OchatSchedule>? items,
    bool? loading,
    DateTime? selected,
    ScheduleMode? mode,
    String? error,
    bool clearError = false,
  }) => ScheduleState(
    items: items ?? this.items,
    loading: loading ?? this.loading,
    selected: selected ?? this.selected,
    mode: mode ?? this.mode,
    error: clearError ? null : error ?? this.error,
  );
}

class ScheduleViewModel
    extends AutoDisposeFamilyNotifier<ScheduleState, OchatSession>
    with SessionGuard<ScheduleState, OchatSession> {
  late ScheduleRepository _repository;
  int _loadVersion = 0;

  @override
  OchatSession get session => arg;

  @override
  ScheduleState build(OchatSession arg) {
    _repository = ref.watch(scheduleRepositoryProvider(arg));
    bind();
    scheduleMicrotask(() {
      if (alive) unawaited(load());
    });
    return ScheduleState();
  }

  @override
  void reportError(String message) => state = state.copyWith(error: message);
  void clearError() => state = state.copyWith(clearError: true);

  Future<void> load() async {
    if (session.serverUrl == null) return;
    final version = ++_loadVersion;
    state = state.copyWith(loading: true);
    await attempt(() async {
      final items = await _repository.mine();
      if (alive && version == _loadVersion) {
        state = state.copyWith(items: List.unmodifiable(items));
      }
    });
    if (alive && version == _loadVersion) {
      state = state.copyWith(loading: false);
    }
  }

  void select(DateTime day) => state = state.copyWith(selected: day);
  void setMode(ScheduleMode mode) => state = state.copyWith(mode: mode);

  /// 월 보기에서 날짜를 누르면 그날의 일 보기로 간다.
  void openDay(DateTime day) =>
      state = state.copyWith(selected: day, mode: ScheduleMode.day);

  /// 보기 단위(월, 주, 일)만큼 앞([direction] -1)이나 뒤(1)로 옮긴다.
  void step(int direction) {
    final s = state.selected;
    state = state.copyWith(
      selected: switch (state.mode) {
        ScheduleMode.month => DateTime(s.year, s.month + direction, 1),
        ScheduleMode.week => s.add(Duration(days: 7 * direction)),
        ScheduleMode.day => s.add(Duration(days: direction)),
      },
    );
  }

  /// 내가 만들었거나 관리자면 고치고 지울 수 있다.
  bool canEdit(OchatSchedule item) =>
      item.createdBy.isEmpty ||
      item.createdBy == session.user?.username ||
      session.user?.role == 'master';

  /// 저장하고 목록을 다시 불러온다. 실패하면 보여 줄 문구, 성공하면 null.
  Future<String?> save({
    String? id,
    required String content,
    required DateTime start,
    required int durationMinutes,
    required String channelId,
  }) async {
    try {
      await _repository.save(
        id: id,
        content: content,
        scheduledAt: start,
        endAt: start.add(Duration(minutes: durationMinutes)),
        channelId: channelId,
      );
    } catch (error) {
      return await failureMessage(session, error, '일정을 저장하지 못했습니다.') ??
          '일정을 저장하지 못했습니다.';
    }
    if (alive) unawaited(load());
    return null;
  }

  Future<void> delete(OchatSchedule item) => attempt(() async {
    await _repository.delete(item.id);
    if (alive) await load();
  });
}
