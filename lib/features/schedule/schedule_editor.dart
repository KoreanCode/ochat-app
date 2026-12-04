import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/design/ochat_design.dart';
import '../../core/models/ochat_models.dart';
import '../../core/session/ochat_session.dart';
import '../chat/chat_controller.dart';
import 'presentation/schedule_view_model.dart';

class ScheduleEditor extends ConsumerStatefulWidget {
  const ScheduleEditor({
    super.key,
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
  ConsumerState<ScheduleEditor> createState() => _ScheduleEditorState();
}

// 입력 중인 값은 편집기가 소유하고, 저장은 ViewModel에 맡긴다.
class _ScheduleEditorState extends ConsumerState<ScheduleEditor> {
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
    final error = await ref
        .read(scheduleViewModelProvider(widget.session).notifier)
        .save(
          id: widget.item?.id,
          content: _content.text.trim(),
          start: DateTime(
            _date.year,
            _date.month,
            _date.day,
            _time.hour,
            _time.minute,
          ),
          durationMinutes: _durationMinutes,
          channelId: _channelId!,
        );
    if (!mounted) return;
    if (error == null) return Navigator.pop(context, true);
    setState(() {
      _error = error;
      _saving = false;
    });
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
