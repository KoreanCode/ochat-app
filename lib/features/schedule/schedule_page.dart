import 'package:flutter/material.dart';

import '../../core/api/ochat_api.dart';
import '../../core/design/ochat_design.dart';
import '../../core/models/ochat_models.dart';
import '../../core/session/ochat_session.dart';
import '../chat/chat_controller.dart';

class SchedulePage extends StatefulWidget {
  const SchedulePage({
    super.key,
    required this.session,
    required this.chat,
    required this.onOpenChannel,
  });
  final Future<void> Function(String) onOpenChannel;
  final OchatSession session;
  final ChatController chat;

  @override
  State<SchedulePage> createState() => _SchedulePageState();
}

class _SchedulePageState extends State<SchedulePage> {
  List<OchatSchedule> _items = [];
  bool _loading = true;
  DateTime _selected = DateTime.now();
  String _mode = 'day';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final serverUrl = widget.session.serverUrl;
    if (serverUrl == null) return;
    setState(() => _loading = true);
    try {
      final items = await widget.session.api.mySchedules(serverUrl);
      items.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
      if (mounted) setState(() => _items = items);
    } on ApiUnauthorizedException {
      await widget.session.logout();
    } on ApiException catch (error) {
      if (mounted) _showError(error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit([OchatSchedule? item]) async {
    final saved = await showModalBottomSheet<OchatSchedule>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.surfaceRaised,
      builder: (_) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: _ScheduleEditor(
            session: widget.session,
            chat: widget.chat,
            item: item,
            initialDate: _selected,
          ),
        ),
      ),
    );
    if (saved != null) await _load();
  }

  Future<void> _delete(OchatSchedule item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('일정 삭제'),
        content: Text('‘${item.content}’ 일정을 삭제할까요?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('삭제'),
          ),
        ],
      ),
    );
    if (confirmed != true || widget.session.serverUrl == null) return;
    try {
      await widget.session.api.deleteSchedule(
        widget.session.serverUrl!,
        item.id,
      );
      await _load();
    } on ApiException catch (error) {
      if (mounted) _showError(error.message);
    }
  }

  void _showError(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));
  String _date(DateTime value) => '${value.month}월 ${value.day}일';
  String _time(DateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';

  Future<void> _details(OchatSchedule item) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(item.content),
              subtitle: Text(
                '${_date(item.scheduledAt)} ${_time(item.scheduledAt)} – ${_time(item.endAt ?? item.scheduledAt.add(Duration(minutes: 30)))}',
              ),
            ),
            if (item.channelId.isNotEmpty)
              ListTile(
                leading: Icon(Icons.chat_outlined),
                title: Text('연결 채널로 이동'),
                onTap: () => Navigator.pop(context, 'chat'),
              ),
            if (item.createdBy.isEmpty ||
                item.createdBy == widget.session.user?.username ||
                widget.session.user?.role == 'master') ...[
              ListTile(
                title: Text('수정'),
                onTap: () => Navigator.pop(context, 'edit'),
              ),
              ListTile(
                title: Text('삭제'),
                onTap: () => Navigator.pop(context, 'delete'),
              ),
            ],
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (action == 'chat') await widget.onOpenChannel(item.channelId);
    if (action == 'edit') await _edit(item);
    if (action == 'delete') await _delete(item);
  }

  DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: EdgeInsets.all(12),
        child: Row(
          children: [
            IconButton(
              tooltip: '이전',
              onPressed: () => setState(
                () => _selected = _mode == 'month'
                    ? DateTime(_selected.year, _selected.month - 1, 1)
                    : _selected.subtract(
                        Duration(days: _mode == 'week' ? 7 : 1),
                      ),
              ),
              icon: Icon(Icons.chevron_left),
            ),
            Expanded(
              child: TextButton(
                onPressed: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _selected,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                  );
                  if (d != null && mounted) setState(() => _selected = d);
                },
                child: Text(
                  '${_selected.year}. ${_selected.month}. ${_selected.day}',
                ),
              ),
            ),
            IconButton(
              tooltip: '다음',
              onPressed: () => setState(
                () => _selected = _mode == 'month'
                    ? DateTime(_selected.year, _selected.month + 1, 1)
                    : _selected.add(Duration(days: _mode == 'week' ? 7 : 1)),
              ),
              icon: Icon(Icons.chevron_right),
            ),
            IconButton(
              tooltip: '일정 추가',
              onPressed: () => _edit(),
              icon: Icon(Icons.add),
            ),
          ],
        ),
      ),
      SegmentedButton<String>(
        showSelectedIcon: false,
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? const Color(0xFF3A281A)
                : Colors.transparent,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? Colors.white
                : context.colors.secondaryText,
          ),
          overlayColor: const WidgetStatePropertyAll(Colors.transparent),
          splashFactory: NoSplash.splashFactory,
        ),
        segments: [
          ButtonSegment(value: 'month', label: Text('월')),
          ButtonSegment(value: 'week', label: Text('주')),
          ButtonSegment(value: 'day', label: Text('일')),
        ],
        selected: {_mode},
        onSelectionChanged: (v) => setState(() => _mode = v.first),
      ),
      SizedBox(height: 12),
      Expanded(
        child: _loading
            ? Center(child: CircularProgressIndicator())
            : _mode == 'month'
            ? _month()
            : _timeGrid(),
      ),
    ],
  );
  Widget _month() {
    final first = DateTime(_selected.year, _selected.month, 1);
    final start = first.subtract(Duration(days: first.weekday % 7));
    return Column(
      children: [
        Row(
          children: [
            for (final label in ['일', '월', '화', '수', '목', '금', '토'])
              Expanded(child: Center(child: Text(label))),
          ],
        ),
        Expanded(
          child: GridView.builder(
            padding: EdgeInsets.all(8),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              childAspectRatio: .65,
            ),
            itemCount: 42,
            itemBuilder: (context, index) {
              final day = start.add(Duration(days: index));
              final items = _items
                  .where((i) => _day(i.scheduledAt) == day)
                  .toList();
              return InkWell(
                onTap: () => setState(() {
                  _selected = day;
                  _mode = 'day';
                }),
                child: Container(
                  margin: EdgeInsets.all(2),
                  padding: EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: _day(_selected) == day
                        ? context.colors.selected
                        : null,
                    border: Border.all(color: context.colors.border),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${day.day}',
                        style: TextStyle(
                          color: day.month == _selected.month
                              ? context.colors.primaryText
                              : context.colors.tertiaryText,
                        ),
                      ),
                      for (final item in items.take(2))
                        Text(
                          item.content,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            color: context.colors.accent,
                          ),
                        ),
                      if (items.length > 2)
                        Text('+${items.length - 2}', style: OchatText.caption),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _timeGrid() {
    final start = _mode == 'week'
        ? _day(_selected).subtract(Duration(days: _selected.weekday - 1))
        : _day(_selected);
    final days = _mode == 'week' ? 7 : 1;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = days == 1
            ? constraints.maxWidth
            : (constraints.maxWidth < 700 ? 840.0 : constraints.maxWidth);
        final column = (width - 48) / days;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: width,
            child: Column(
              children: [
                SizedBox(
                  height: 32,
                  child: Row(
                    children: [
                      SizedBox(width: 48),
                      for (var d = 0; d < days; d++)
                        SizedBox(
                          width: column,
                          child: Center(
                            child: Text(_date(start.add(Duration(days: d)))),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    child: SizedBox(
                      height: 24 * 60,
                      width: width,
                      child: Stack(
                        children: [
                          for (var h = 0; h < 24; h++)
                            Positioned(
                              top: h * 60.0,
                              left: 0,
                              right: 0,
                              height: 60,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    width: 48,
                                    child: Text(
                                      '${h.toString().padLeft(2, '0')}:00',
                                      style: OchatText.caption,
                                    ),
                                  ),
                                  Expanded(child: Divider(height: 1)),
                                ],
                              ),
                            ),
                          for (var d = 0; d < days; d++)
                            ..._dayEvents(
                              start.add(Duration(days: d)),
                              48 + d * column,
                              column,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  List<Widget> _dayEvents(DateTime day, double left, double width) {
    final end = day.add(Duration(days: 1));
    final items =
        _items
            .where(
              (i) =>
                  i.scheduledAt.isBefore(end) &&
                  (i.endAt ?? i.scheduledAt.add(Duration(minutes: 30))).isAfter(
                    day,
                  ),
            )
            .toList()
          ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    // Partition overlapping intervals into columns, including events spanning midnight.
    final lanes = <DateTime>[];
    final placements =
        <({OchatSchedule item, int lane, double top, double height})>[];
    for (final item in items) {
      final a = item.scheduledAt.isBefore(day) ? day : item.scheduledAt;
      final rawEnd = item.endAt ?? item.scheduledAt.add(Duration(minutes: 30));
      final b = rawEnd.isAfter(end) ? end : rawEnd;
      var lane = lanes.indexWhere((e) => !e.isAfter(a));
      if (lane < 0) {
        lane = lanes.length;
        lanes.add(b);
      } else {
        lanes[lane] = b;
      }
      placements.add((
        item: item,
        lane: lane,
        top: a.difference(day).inMinutes.toDouble(),
        height: b.difference(a).inMinutes.toDouble().clamp(24, 1440),
      ));
    }
    final count = lanes.isEmpty ? 1 : lanes.length;
    return [
      for (final p in placements)
        Positioned(
          top: p.top,
          left: left + p.lane * width / count + 2,
          width: width / count - 4,
          height: p.height,
          child: Material(
            color: context.colors.selected,
            borderRadius: BorderRadius.circular(6),
            child: InkWell(
              onTap: () => _details(p.item),
              child: Container(
                padding: EdgeInsets.all(4),
                decoration: BoxDecoration(
                  border: Border.all(color: context.colors.strongBorder),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${_time(p.item.scheduledAt)} ${p.item.content}',
                  overflow: TextOverflow.ellipsis,
                  maxLines: p.height > 50 ? 3 : 1,
                  style: TextStyle(fontSize: 12, color: context.colors.accent),
                ),
              ),
            ),
          ),
        ),
    ];
  }
}

class _ScheduleEditor extends StatefulWidget {
  const _ScheduleEditor({
    required this.session,
    required this.chat,
    this.item,
    required this.initialDate,
  });
  final DateTime initialDate;
  final OchatSession session;
  final ChatController chat;
  final OchatSchedule? item;
  @override
  State<_ScheduleEditor> createState() => _ScheduleEditorState();
}

class _ScheduleEditorState extends State<_ScheduleEditor> {
  late final TextEditingController _content;
  late DateTime _date;
  late TimeOfDay _time;
  bool _saving = false;
  String? _channelId;
  int _durationMinutes = 30;
  String? _error;

  @override
  void initState() {
    super.initState();
    _content = TextEditingController(text: widget.item?.content ?? '');
    _channelId = widget.item?.channelId.isNotEmpty == true
        ? widget.item!.channelId
        : widget.chat.channels.firstOrNull?.id;
    if (widget.item?.endAt != null) {
      _durationMinutes = widget.item!.endAt!
          .difference(widget.item!.scheduledAt)
          .inMinutes;
    }
    _date = widget.item?.scheduledAt ?? widget.initialDate;
    _time = TimeOfDay.fromDateTime(widget.item?.scheduledAt ?? DateTime.now());
  }

  @override
  void dispose() {
    _content.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_content.text.trim().isEmpty) {
      setState(() => _error = '일정 제목을 입력해주세요.');
      return;
    }
    if (_channelId == null || widget.session.serverUrl == null) {
      setState(() => _error = '채널 정보를 불러오지 못했습니다.');
      return;
    }
    setState(() => _saving = true);
    try {
      final start = DateTime(
        _date.year,
        _date.month,
        _date.day,
        _time.hour,
        _time.minute,
      );
      final saved = await widget.session.api.saveSchedule(
        widget.session.serverUrl!,
        id: widget.item?.id,
        content: _content.text.trim(),
        scheduledAt: start,
        endAt: start.add(Duration(minutes: _durationMinutes)),
        channelId: _channelId!,
      );
      if (mounted) Navigator.pop(context, saved);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      20,
      12,
      20,
      20 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(child: SizedBox(width: 36, child: Divider(thickness: 3))),
        SizedBox(height: 12),
        Text(
          widget.item == null ? '일정 추가' : '일정 수정',
          style: OchatText.heading2,
        ),
        SizedBox(height: 16),
        TextField(
          controller: _content,
          autofocus: true,
          decoration: InputDecoration(labelText: '일정 제목'),
        ),
        SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: widget.chat.channels.any((c) => c.id == _channelId)
              ? _channelId
              : null,
          isExpanded: true,
          decoration: InputDecoration(labelText: '연결 채널'),
          items: [
            for (final c in widget.chat.channels)
              DropdownMenuItem(value: c.id, child: Text(c.label)),
          ],
          onChanged: (v) => setState(() => _channelId = v),
        ),
        SizedBox(height: 12),
        DropdownButtonFormField<int>(
          initialValue: _durationMinutes,
          decoration: InputDecoration(labelText: '일정 길이'),
          items: [
            for (final m in ({
              15,
              30,
              60,
              90,
              120,
              240,
              _durationMinutes,
            }.toList()..sort()))
              DropdownMenuItem(value: m, child: Text('$m분')),
          ],
          onChanged: (v) => setState(() => _durationMinutes = v ?? 30),
        ),
        SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () async {
                  final date = await showDatePicker(
                    context: context,
                    locale: Locale('ko', 'KR'),
                    initialDate: _date,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                  );
                  if (date != null) setState(() => _date = date);
                },
                icon: Icon(Icons.calendar_today_outlined),
                label: Text('${_date.year}.${_date.month}.${_date.day}'),
              ),
            ),
            SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () async {
                  final time = await showTimePicker(
                    context: context,
                    initialTime: _time,
                  );
                  if (time != null) setState(() => _time = time);
                },
                icon: Icon(Icons.schedule_outlined),
                label: Text(_time.format(context)),
              ),
            ),
          ],
        ),
        if (_error != null)
          Padding(
            padding: EdgeInsets.only(top: 10),
            child: Text(
              _error!,
              style: TextStyle(color: context.colors.danger),
            ),
          ),
        SizedBox(height: 12),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? '저장 중...' : '저장'),
        ),
      ],
    ),
  );
}
