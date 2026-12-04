import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/session/ochat_session.dart';
import 'presentation/attendance_view_model.dart';

class AttendancePage extends ConsumerWidget {
  const AttendancePage({super.key, required this.session});
  final OchatSession session;

  static String _time(DateTime? value) => value == null
      ? '—'
      : '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = attendanceViewModelProvider(session);
    final state = ref.watch(provider);
    final model = ref.read(provider.notifier);
    ref.listen(provider.select((s) => s.error), (_, error) {
      if (error == null) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error)));
      model.clearError();
    });
    final today = state.today;
    return RefreshIndicator(
      onRefresh: model.refresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('오늘 출결', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: state.canClockIn ? model.clockIn : null,
                  child: Text('출근 ${_time(today?.clockIn)}'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: state.canClockOut ? model.clockOut : null,
                  child: Text('퇴근 ${_time(today?.clockOut)}'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              IconButton(
                onPressed: () => model.shiftMonth(-1),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Center(
                  child: Text('${state.month.year}년 ${state.month.month}월'),
                ),
              ),
              IconButton(
                onPressed: () => model.shiftMonth(1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          if (model.isAdmin)
            CheckboxListTile(
              title: const Text('전체 직원 출결'),
              value: state.everyone,
              onChanged: (v) => model.showEveryone(v ?? false),
            ),
          if (state.loading || state.busy) const LinearProgressIndicator(),
          for (final record in state.records)
            ListTile(
              title: Text(
                '${record.date} ${state.everyone ? record.displayName ?? record.username : ''}',
              ),
              subtitle: Text(
                '출근 ${_time(record.clockIn)} · 퇴근 ${_time(record.clockOut)}',
              ),
            ),
          if (!state.loading && state.records.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('출결 기록이 없습니다.')),
            ),
        ],
      ),
    );
  }
}
