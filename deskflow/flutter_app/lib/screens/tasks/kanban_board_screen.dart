import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/constants.dart';
import '../../core/app_locale_controller.dart';
import '../../models/profile.dart';
import '../../models/project.dart';
import '../../models/task.dart';
import '../../services/task_service.dart';
import '../../widgets/kanban_column.dart';
import 'create_task_dialog.dart';

class KanbanBoardScreen extends StatefulWidget {
  final Project project;
  final List<Profile> orgMembers;
  final Set<String> permissions;
  const KanbanBoardScreen({
    super.key,
    required this.project,
    required this.orgMembers,
    required this.permissions,
  });

  @override
  State<KanbanBoardScreen> createState() => _KanbanBoardScreenState();
}

class _KanbanBoardScreenState extends State<KanbanBoardScreen> {
  final _taskService = TaskService();
  List<Task> _tasks = [];
  RealtimeChannel? _channel;
  bool _loading = true;
  String? _loadError;
  TaskStatus _mobileStatus = TaskStatus.todo;

  String? get _currentUserId => Supabase.instance.client.auth.currentUser?.id;
  bool get _ar => appLocaleController.isArabic;

  String _statusLabel(TaskStatus status) {
    if (!_ar) return status.label;
    switch (status) {
      case TaskStatus.todo: return 'قيد الانتظار';
      case TaskStatus.inProgress: return 'قيد التنفيذ';
      case TaskStatus.inReview: return 'قيد المراجعة';
      case TaskStatus.done: return 'مكتملة';
    }
  }

  bool _canMove(Task task) =>
      widget.permissions.contains('tasks.update') ||
      (widget.permissions.contains('tasks.update_own') && task.assignedTo == _currentUserId);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final tasks = await _taskService.fetchTasksForProject(widget.project.id);
      if (!mounted) return;
      setState(() {
        _tasks = tasks;
        _loading = false;
        _loadError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e.toString();
        _loading = false;
      });
      return;
    }

    await _channel?.unsubscribe();
    _channel = _taskService.subscribeToProjectTasks(widget.project.id, (task, eventType) {
      if (!mounted) return;
      setState(() {
        _tasks.removeWhere((t) => t.id == task.id);
        if (eventType != 'delete') _tasks.add(task);
      });
    });
  }

  @override
  void dispose() {
    _channel?.unsubscribe();
    super.dispose();
  }

  List<Task> _byStatus(TaskStatus status) => _tasks.where((t) => t.status == status).toList();

  Future<void> _onDrop(Task task, TaskStatus newStatus) async {
    if (task.status == newStatus || !_canMove(task)) return;
    setState(() {
      _tasks = _tasks.map((t) => t.id == task.id ? t.copyWith(status: newStatus) : t).toList();
    });
    try {
      await _taskService.moveTask(task, newStatus);
    } catch (e) {
      if (!mounted) return;
      await _load();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${_ar ? 'تعذر تحديث المهمة' : 'Could not update task'}: $e')),
      );
    }
  }

  Future<void> _createTask() async {
    final created = await showDialog<bool>(
      context: context,
      builder: (_) => CreateTaskDialog(
        organizationId: widget.project.organizationId,
        projectId: widget.project.id,
        orgMembers: widget.orgMembers,
      ),
    );
    if (created == true) _load();
  }

  Widget _column(TaskStatus status) => KanbanColumn(
    status: status,
    tasks: _byStatus(status),
    onTaskDropped: _onDrop,
    canDragTask: _canMove,
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.project.name)),
      floatingActionButton: widget.permissions.contains('tasks.create')
          ? FloatingActionButton.extended(
              onPressed: _createTask,
              icon: const Icon(Icons.add),
              label: Text(_ar ? 'مهمة جديدة' : 'New Task'),
            )
          : null,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
              ? Center(child: Text('${_ar ? 'تعذر تحميل المهام' : 'Could not load tasks'}: $_loadError'))
              : LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth < 760) {
                      return Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          children: [
                            DropdownButtonFormField<TaskStatus>(
                              initialValue: _mobileStatus,
                              isExpanded: true,
                              decoration: InputDecoration(
                                labelText: _ar ? 'حالة المهام' : 'Task status',
                              ),
                              items: TaskStatus.values.map((status) => DropdownMenuItem(
                                value: status,
                                child: Text('${_statusLabel(status)} (${_byStatus(status).length})'),
                              )).toList(),
                              onChanged: (status) {
                                if (status != null) setState(() => _mobileStatus = status);
                              },
                            ),
                            const SizedBox(height: 10),
                            _column(_mobileStatus),
                          ],
                        ),
                      );
                    }

                    return Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          for (final status in TaskStatus.values) ...[
                            _column(status),
                            if (status != TaskStatus.values.last) const SizedBox(width: 12),
                          ],
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}
