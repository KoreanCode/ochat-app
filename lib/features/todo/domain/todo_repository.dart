import '../../../core/models/ochat_models.dart';

class TodoDraft {
  const TodoDraft({
    this.id,
    required this.title,
    required this.description,
    required this.priority,
    required this.category,
    this.dueDate,
    this.status = 'active',
  });
  final String? id;
  final String title;
  final String description;
  final String priority;
  final String category;
  final DateTime? dueDate;
  final String status;

  factory TodoDraft.fromTodo(OchatTodo todo, {String? status}) => TodoDraft(
    id: todo.id,
    title: todo.title,
    description: todo.description,
    priority: todo.priority,
    category: todo.category,
    dueDate: todo.dueDate,
    status: status ?? todo.status,
  );
}

abstract interface class TodoRepository {
  Future<List<OchatTodo>> load();
  Future<OchatTodo> save(TodoDraft draft);
  Future<void> delete(String id);
  void dispose();
}
