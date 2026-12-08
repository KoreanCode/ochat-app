import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'presentation/todo_view_model.dart';
import 'presentation/todo_sheets.dart';
import '../../core/ochat_ui.dart';
import '../../core/models/ochat_models.dart';
import '../../core/session/ochat_session.dart';

class TodoPage extends ConsumerStatefulWidget {
  const TodoPage({super.key, required this.session});
  final OchatSession session;
  @override
  ConsumerState<TodoPage> createState() => _TodoPageState();
}

class _TodoPageState extends ConsumerState<TodoPage> {
  TodoViewModel get _viewModel =>
      ref.read(todoViewModelProvider(widget.session).notifier);

  Future<void> _load() => _viewModel.refresh();
  Future<void> _toggle(OchatTodo todo) => _viewModel.toggle(todo);

  Future<void> _delete(OchatTodo todo) async {
    final accepted = await confirmAction(
      context,
      '할 일 삭제',
      message: '‘${todo.title}’을(를) 삭제할까요?',
      confirmLabel: '삭제',
      destructive: true,
    );
    if (accepted != true) return;
    if (!mounted) return;
    await _viewModel.delete(todo);
  }

  Future<void> _edit([OchatTodo? todo]) async {
    await showOchatSheet<OchatTodo>(
      context,
      builder: (context) => TodoEditor(onSave: _viewModel.save, todo: todo),
    );
  }

  Future<void> _showDetail(OchatTodo todo) async {
    final action = await showOchatSheet<TodoDetailAction>(
      context,
      builder: (context) => TodoDetailSheet(todo: todo),
    );
    if (!mounted) return;
    if (action == TodoDetailAction.edit) {
      await _edit(todo);
    } else if (action == TodoDetailAction.toggle) {
      await _toggle(todo);
    } else if (action == TodoDetailAction.delete) {
      await _delete(todo);
    }
  }

  String _dueLabel(DateTime? date) {
    if (date == null) return '';
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day);
    final target = DateTime(date.year, date.month, date.day);
    final days = target.difference(start).inDays;
    if (days < 0) return '${days.abs()}일 지남';
    if (days == 0) return '오늘';
    if (days == 1) return '내일';
    return '$days일 후';
  }

  Widget _filterGroup(
    String label,
    List<(String, String)> items,
    String selected,
    ValueChanged<String> update,
  ) {
    final icon = switch (label) {
      '상태' => Icons.radio_button_checked_outlined,
      '우선순위' => Icons.flag_outlined,
      _ => Icons.sell_outlined,
    };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 78,
          height: OchatSpace.control,
          child: Row(
            children: [
              Icon(icon, size: 14, color: context.colors.tertiaryText),
              SizedBox(width: 5),
              Text(
                label,
                style: OchatText.caption.copyWith(
                  color: context.colors.tertiaryText,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Wrap(
            spacing: OchatSpace.x3,
            runSpacing: 4,
            children: [
              for (final item in items)
                TextButton(
                  onPressed: () => update(item.$1),
                  style: TextButton.styleFrom(
                    minimumSize: Size(0, OchatSpace.control),
                    padding: EdgeInsets.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    overlayColor: Colors.transparent,
                    splashFactory: NoSplash.splashFactory,
                    foregroundColor: selected == item.$1
                        ? context.colors.primary
                        : context.colors.tertiaryText,
                    textStyle: TextStyle(fontSize: 13),
                  ),
                  child: Text(item.$2),
                ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final model = ref.watch(todoViewModelProvider(widget.session));
    final visible = model.visible;
    final active = model.todos.where((todo) => !todo.completed).length;
    final completed = model.todos.length - active;
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            OchatSpace.x4,
            14,
            OchatSpace.x4,
            OchatSpace.x2,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '$active개 진행 중, $completed개 완료',
                  style: TextStyle(color: context.colors.tertiaryText),
                ),
              ),
              OutlinedButton(
                onPressed: _viewModel.toggleFilters,
                style: OutlinedButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: Size(OchatSpace.control, OchatSpace.control),
                  side: BorderSide(
                    color: model.filtersOpen
                        ? context.colors.primary
                        : context.colors.border,
                  ),
                ),
                child: Semantics(
                  label: '할 일 필터',
                  button: true,
                  child: Icon(
                    Icons.filter_alt_outlined,
                    size: 19,
                    color: model.filtersOpen
                        ? context.colors.primary
                        : context.colors.secondaryText,
                  ),
                ),
              ),
              OchatGap.w2,
              FilledButton.icon(
                onPressed: () => _edit(),
                icon: Icon(Icons.add, size: 18),
                label: Text('할 일 추가'),
              ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: OchatSpace.x4),
          child: TextField(
            onChanged: _viewModel.search,
            decoration: InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: '할 일 검색',
            ),
          ),
        ),
        if (model.filtersOpen)
          Padding(
            padding: EdgeInsets.fromLTRB(
              OchatSpace.x4,
              OchatSpace.x3,
              OchatSpace.x4,
              OchatSpace.x2,
            ),
            child: OchatPanel(
              padding: EdgeInsets.all(OchatSpace.x3),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _filterGroup(
                  '상태',
                  [('all', '전체'), ('active', '진행 중'), ('completed', '완료')],
                  model.filter,
                  _viewModel.filterBy,
                ),
                SizedBox(height: 10),
                _filterGroup(
                  '우선순위',
                  [
                    ('all', '전체'),
                    ('high', '높음'),
                    ('medium', '보통'),
                    ('low', '낮음'),
                  ],
                  model.priority,
                  _viewModel.prioritize,
                ),
                SizedBox(height: 10),
                _filterGroup(
                  '카테고리',
                  [
                    ('all', '전체'),
                    ('개발', '개발'),
                    ('디자인', '디자인'),
                    ('QA', 'QA'),
                    ('관리', '관리'),
                    ('기타', '기타'),
                  ],
                  model.category,
                  _viewModel.categorize,
                ),
              ],
            ),
          ),
        if (!model.filtersOpen) OchatGap.h3,
        Divider(height: 1),
        if (model.error != null)
          AsyncFeedback(message: model.error!, onRetry: _load),
        Expanded(
          child: model.loading
              ? Semantics(label: '할 일 불러오는 중', child: const OchatLoading())
              : visible.isEmpty
              ? AsyncFeedback(
                  message: '표시할 할 일이 없습니다.',
                  icon: Icons.task_alt,
                  onRetry: _load,
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: EdgeInsets.all(OchatSpace.x3),
                    itemCount: visible.length,
                    separatorBuilder: (_, _) => OchatGap.h2,
                    itemBuilder: (context, index) {
                      final todo = visible[index];
                      final priorityColor = switch (todo.priority) {
                        'high' => context.colors.danger,
                        'medium' => context.colors.primary,
                        _ => context.colors.tertiaryText,
                      };
                      return Material(
                        color: context.colors.surface,
                        borderRadius: OchatCorners.surface,
                        child: InkWell(
                          borderRadius: OchatCorners.surface,
                          onTap: () => _showDetail(todo),
                          child: Padding(
                            padding: EdgeInsets.all(OchatSpace.x2),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                IconButton(
                                  onPressed: model.busyIds.contains(todo.id)
                                      ? null
                                      : () => _toggle(todo),
                                  icon: Icon(
                                    todo.completed
                                        ? Icons.check_circle
                                        : Icons.radio_button_unchecked,
                                    color: todo.completed
                                        ? context.colors.primary
                                        : context.colors.tertiaryText,
                                  ),
                                ),
                                Expanded(
                                  child: Padding(
                                    padding: EdgeInsets.symmetric(
                                      vertical: OchatSpace.x2,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          todo.title,
                                          style: TextStyle(
                                            decoration: todo.completed
                                                ? TextDecoration.lineThrough
                                                : null,
                                            color: todo.completed
                                                ? context.colors.tertiaryText
                                                : context.colors.primaryText,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        if (todo.description.isNotEmpty)
                                          Padding(
                                            padding: EdgeInsets.only(top: 3),
                                            child: Text(
                                              todo.description,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: OchatText.caption.copyWith(
                                                color:
                                                    context.colors.tertiaryText,
                                              ),
                                            ),
                                          ),
                                        SizedBox(height: 7),
                                        Wrap(
                                          spacing: 6,
                                          children: [
                                            if (todo.category.isNotEmpty)
                                              OchatTag(
                                                label: todo.category,
                                                icon: Icons.sell_outlined,
                                              ),
                                            if (todo.dueDate != null)
                                              OchatTag(
                                                label: _dueLabel(todo.dueDate),
                                                color:
                                                    _dueLabel(todo.dueDate) ==
                                                            '오늘' ||
                                                        _dueLabel(
                                                          todo.dueDate,
                                                        ).contains('지남')
                                                    ? context.colors.danger
                                                    : null,
                                              ),
                                            OchatTag(
                                              label: todo.priority == 'high'
                                                  ? '높음'
                                                  : todo.priority == 'low'
                                                  ? '낮음'
                                                  : '보통',
                                              color: priorityColor,
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                IconButton(
                                  onPressed: model.busyIds.contains(todo.id)
                                      ? null
                                      : () => _delete(todo),
                                  icon: Icon(
                                    Icons.delete_outline,
                                    size: 20,
                                    color: context.colors.tertiaryText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}
