import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/ochat_models.dart';
import '../../../core/session/ochat_session.dart';
import '../../../core/session/session_api.dart';
import '../../schedule/data/schedule_repository.dart';
import '../../schedule/presentation/schedule_view_model.dart';

final homeDashboardViewModelProvider = NotifierProvider.autoDispose
    .family<HomeDashboardViewModel, HomeDashboardState, OchatSession>(
      HomeDashboardViewModel.new,
    );

class HomeDashboardState {
  const HomeDashboardState({
    this.summary,
    this.schedules = const [],
    this.loading = true,
    this.error,
  });

  /// 아직 불러오지 못했으면 null.
  final OchatDashboardSummary? summary;

  /// 오늘 이후의 일정, 시작 순서.
  final List<OchatSchedule> schedules;
  final bool loading;

  /// 화면 위쪽 배너에 계속 보여 주는 오류 문구.
  final String? error;

  List<OchatSchedule> get todaySchedules =>
      schedules.where((item) => _isToday(item.scheduledAt)).toList();
  List<OchatDashboardTodo> get todayTodos =>
      summary?.todos
          .where((todo) => todo.dueDate != null && _isToday(todo.dueDate!))
          .toList() ??
      const [];

  static bool _isToday(DateTime value) => dayOf(value) == dayOf(DateTime.now());
}

class HomeDashboardViewModel
    extends AutoDisposeFamilyNotifier<HomeDashboardState, OchatSession> {
  late ScheduleRepository _schedules;
  bool _alive = false;
  int _loadVersion = 0;

  @override
  HomeDashboardState build(OchatSession arg) {
    _schedules = ref.watch(scheduleRepositoryProvider(arg));
    _alive = true;
    ref.onDispose(() => _alive = false);
    scheduleMicrotask(() {
      if (_alive) unawaited(load());
    });
    return const HomeDashboardState();
  }

  Future<void> load() async {
    final url = arg.serverUrl;
    if (url == null) return;
    final version = ++_loadVersion;
    state = HomeDashboardState(
      summary: state.summary,
      schedules: state.schedules,
    );
    // 한쪽이 실패해도 다른 쪽 결과는 보여 준다.
    final today = dayOf(DateTime.now());
    final (summaryResult, schedulesResult) = await (
      _capture(arg.api.dashboardSummary(url)),
      _capture(_schedules.mine()),
    ).wait;
    final summary = summaryResult.$1;
    final schedules = schedulesResult.$1
        ?.where((item) => !item.scheduledAt.isBefore(today))
        .toList();
    final failure = summaryResult.$2 ?? schedulesResult.$2;
    final error = failure == null
        ? null
        : await failureMessage(arg, failure, '홈 정보를 불러오지 못했습니다.');
    if (!_alive || version != _loadVersion) return;
    state = HomeDashboardState(
      summary: summary ?? state.summary,
      schedules: schedules ?? state.schedules,
      loading: false,
      error: error,
    );
  }

  Future<(T?, Object?)> _capture<T>(Future<T> future) => future.then(
    (value) => (value, null),
    onError: (Object error) => (null, error),
  );
}
