import 'package:flutter/material.dart';
import '../../core/session/ochat_session.dart';
import '../../core/widgets/action_dialogs.dart';

class AttendancePage extends StatefulWidget {
  const AttendancePage({super.key, required this.session});
  final OchatSession session;
  @override
  State<AttendancePage> createState() => _AttendancePageState();
}

class _AttendancePageState extends State<AttendancePage> {
  DateTime month = DateTime.now();
  Map? today;
  List<dynamic> records = [];
  bool all = false, busy = false, loading = true;
  bool get admin =>
      ['master', 'sub-master'].contains(widget.session.user?.role);
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final s = widget.session;
      final data = await s.api.request(s.serverUrl!, '/api/attendance/today');
      final history = await s.api.request(
        s.serverUrl!,
        '/api/attendance/${all ? 'all' : 'mine'}?year=${month.year}&month=${month.month}',
      );
      if (mounted) {
        setState(() {
          today = data['record'];
          records = history['records'] ?? [];
        });
      }
    } catch (e) {
      if (mounted) showFailure(context, e);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> clock(String action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await widget.session.api.request(
        widget.session.serverUrl!,
        '/api/attendance/$action',
        method: 'POST',
      );
      await load();
    } catch (e) {
      if (mounted) showFailure(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String time(dynamic value) {
    final d = DateTime.tryParse('$value')?.toLocal();
    return d == null
        ? '—'
        : '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: load,
    child: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('오늘 출결', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: FilledButton(
                onPressed: busy || today?['clockIn'] != null
                    ? null
                    : () => clock('clock-in'),
                child: Text('출근 ${time(today?['clockIn'])}'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                onPressed:
                    busy ||
                        today?['clockIn'] == null ||
                        today?['clockOut'] != null
                    ? null
                    : () => clock('clock-out'),
                child: Text('퇴근 ${time(today?['clockOut'])}'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            IconButton(
              onPressed: () {
                setState(() => month = DateTime(month.year, month.month - 1));
                load();
              },
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Center(child: Text('${month.year}년 ${month.month}월')),
            ),
            IconButton(
              onPressed: () {
                setState(() => month = DateTime(month.year, month.month + 1));
                load();
              },
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        if (admin)
          CheckboxListTile(
            title: const Text('전체 직원 출결'),
            value: all,
            onChanged: (v) {
              setState(() => all = v ?? false);
              load();
            },
          ),
        if (loading || busy) const LinearProgressIndicator(),
        for (final record in records)
          ListTile(
            title: Text(
              '${record['date']} ${all ? record['displayName'] ?? record['username'] : ''}',
            ),
            subtitle: Text(
              '출근 ${time(record['clockIn'])} · 퇴근 ${time(record['clockOut'])}',
            ),
          ),
        if (!loading && records.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('출결 기록이 없습니다.')),
          ),
      ],
    ),
  );
}
