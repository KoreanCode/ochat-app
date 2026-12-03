import 'package:flutter/material.dart';
import '../../../core/api/ochat_api.dart';
import '../../../core/design/ochat_design.dart';
import '../../../core/models/ochat_models.dart';
import '../domain/todo_repository.dart';

enum TodoDetailAction { toggle, edit, delete }

class TodoDetailSheet extends StatelessWidget {
  const TodoDetailSheet({super.key, required this.todo});
  final OchatTodo todo;

  String _dueDate() {
    final dueDate = todo.dueDate;
    if (dueDate == null) return '없음';
    return '${dueDate.year}.${dueDate.month.toString().padLeft(2, '0')}.${dueDate.day.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final priorityLabel = switch (todo.priority) {
      'high' => '높음',
      'low' => '낮음',
      _ => '보통',
    };
    final statusLabel = todo.completed ? '완료' : '진행 중';
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: SizedBox(width: 42, child: Divider(thickness: 3))),
              SizedBox(height: 12),
              Row(
                children: [
                  _DetailPill(icon: Icons.flag_outlined, label: priorityLabel),
                  SizedBox(width: 6),
                  _DetailPill(
                    icon: todo.completed
                        ? Icons.check_circle_outline
                        : Icons.radio_button_checked_outlined,
                    label: statusLabel,
                  ),
                  Spacer(),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.close, color: context.colors.tertiaryText),
                    tooltip: '닫기',
                  ),
                ],
              ),
              SizedBox(height: 4),
              Text(todo.title, style: OchatText.heading2),
              SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: context.colors.input,
                  borderRadius: BorderRadius.all(OchatRadius.surface),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '설명',
                      style: TextStyle(
                        fontSize: 12,
                        color: context.colors.tertiaryText,
                      ),
                    ),
                    SizedBox(height: 5),
                    Text(
                      todo.description.isEmpty ? '설명이 없습니다.' : todo.description,
                    ),
                  ],
                ),
              ),
              SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _DetailInfo(
                      icon: Icons.calendar_today_outlined,
                      label: '마감일',
                      value: _dueDate(),
                    ),
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: _DetailInfo(
                      icon: Icons.sell_outlined,
                      label: '카테고리',
                      value: todo.category,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 16),
              FilledButton(
                onPressed: () =>
                    Navigator.pop(context, TodoDetailAction.toggle),
                child: Text(todo.completed ? '진행 중으로 변경' : '완료 처리'),
              ),
              SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () =>
                          Navigator.pop(context, TodoDetailAction.edit),
                      icon: Icon(Icons.edit_outlined, size: 17),
                      label: Text('수정'),
                    ),
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () =>
                          Navigator.pop(context, TodoDetailAction.delete),
                      icon: Icon(
                        Icons.delete_outline,
                        size: 17,
                        color: context.colors.danger,
                      ),
                      label: Text(
                        '삭제',
                        style: TextStyle(color: context.colors.danger),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailPill extends StatelessWidget {
  const _DetailPill({required this.icon, required this.label});
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: context.colors.selected,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: context.colors.primary),
        SizedBox(width: 3),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: context.colors.primary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

class _DetailInfo extends StatelessWidget {
  const _DetailInfo({
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: context.colors.surface,
      borderRadius: BorderRadius.all(OchatRadius.surface),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 14, color: context.colors.primary),
            SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: context.colors.tertiaryText,
              ),
            ),
          ],
        ),
        SizedBox(height: 5),
        Text(value, style: TextStyle(fontWeight: FontWeight.w700)),
      ],
    ),
  );
}

class TodoEditor extends StatefulWidget {
  const TodoEditor({super.key, required this.onSave, this.todo});
  final Future<OchatTodo?> Function(TodoDraft) onSave;
  final OchatTodo? todo;
  @override
  State<TodoEditor> createState() => _TodoEditorState();
}

class _TodoEditorState extends State<TodoEditor> {
  late final TextEditingController _title;
  late final TextEditingController _description;
  late String _priority;
  late String _category;
  late String _status;
  DateTime? _dueDate;
  bool _saving = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    final todo = widget.todo;
    _title = TextEditingController(text: todo?.title ?? '');
    _description = TextEditingController(text: todo?.description ?? '');
    _priority = todo?.priority ?? 'medium';
    _category = todo?.category ?? '개발';
    _status = todo?.status ?? 'active';
    _dueDate = todo?.dueDate;
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_title.text.trim().isEmpty) {
      setState(() => _error = '할 일 제목을 입력해주세요.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final todo = await widget.onSave(
        TodoDraft(
          id: widget.todo?.id,
          title: _title.text.trim(),
          description: _description.text.trim(),
          priority: _priority,
          category: _category,
          dueDate: _dueDate,
          status: _status,
        ),
      );
      if (mounted && todo != null) Navigator.pop(context, todo);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = '할 일을 저장하지 못했습니다. 다시 시도해주세요.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          OchatSpace.x4,
          OchatSpace.x3,
          OchatSpace.x4,
          OchatSpace.x4 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: SizedBox(width: 36, child: Divider(thickness: 3))),
            SizedBox(height: 12),
            Row(
              children: [
                Icon(
                  widget.todo == null ? Icons.add_task : Icons.edit_outlined,
                  size: 18,
                  color: context.colors.primary,
                ),
                SizedBox(width: 7),
                Text(
                  widget.todo == null ? '할 일 추가' : '할 일 수정',
                  style: OchatText.heading2,
                ),
              ],
            ),
            SizedBox(height: 16),
            TextField(
              controller: _title,
              autofocus: true,
              decoration: InputDecoration(labelText: '할 일 제목'),
            ),
            SizedBox(height: 12),
            TextField(
              controller: _description,
              minLines: 2,
              maxLines: 3,
              decoration: InputDecoration(labelText: '설명 (선택)'),
            ),
            SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField(
                    initialValue: _priority,
                    decoration: InputDecoration(labelText: '우선순위'),
                    items: [
                      DropdownMenuItem(value: 'high', child: Text('높음')),
                      DropdownMenuItem(value: 'medium', child: Text('보통')),
                      DropdownMenuItem(value: 'low', child: Text('낮음')),
                    ],
                    onChanged: (value) => setState(() => _priority = value!),
                  ),
                ),
                SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField(
                    initialValue: _category,
                    decoration: InputDecoration(labelText: '카테고리'),
                    items:
                        {
                              ...['개발', '디자인', 'QA', '관리', '기타'],
                              _category,
                            }
                            .map(
                              (value) => DropdownMenuItem(
                                value: value,
                                child: Text(value),
                              ),
                            )
                            .toList(),
                    onChanged: (value) => setState(() => _category = value!),
                  ),
                ),
              ],
            ),
            SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () async {
                final selected = await showDatePicker(
                  context: context,
                  locale: Locale('ko', 'KR'),
                  initialDate: _dueDate ?? DateTime.now(),
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2100),
                );
                if (selected != null) setState(() => _dueDate = selected);
              },
              icon: Icon(Icons.calendar_today_outlined),
              label: Text(
                _dueDate == null
                    ? '마감일 선택'
                    : '${_dueDate!.year}.${_dueDate!.month}.${_dueDate!.day}',
              ),
            ),
            if (_dueDate != null)
              TextButton(
                onPressed: () => setState(() => _dueDate = null),
                child: Text('마감일 지우기'),
              ),
            if (_error != null) ...[
              SizedBox(height: 8),
              Container(
                padding: EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.colors.danger.withValues(alpha: .14),
                  borderRadius: BorderRadius.all(OchatRadius.control),
                  border: Border.all(
                    color: context.colors.danger.withValues(alpha: .45),
                  ),
                ),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: context.colors.danger,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ],
            SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    child: Text('취소'),
                  ),
                ),
                SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: _saving ? null : _save,
                    child: Text(
                      _saving
                          ? '저장 중...'
                          : widget.todo == null
                          ? '추가'
                          : '수정',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
