import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/constants.dart';
import '../../models/profile.dart';
import '../../models/project.dart';
import '../../models/task.dart';
import '../../services/task_service.dart';
import '../../widgets/kanban_column.dart';
import 'create_task_dialog.dart';

/// The Kanban board: TODO -> IN PROGRESS -> IN REVIEW -> DONE.
/// Backed by Supabase Realtime so every teammate viewing the same
/// project sees drags/status-changes appear live, without refreshing.
class KanbanBoardScreen extends StatefulWidget {
  final Project project;
  final List<Profile> orgMembers;
  final UserRole currentUserRole;
  const KanbanBoardScreen({super.key, required this.project, required this.orgMembers, required this.currentUserRole});

  @override
  State<KanbanBoardScreen> createState() => _KanbanBoardScreenState();
}

class _KanbanBoardScreenState extends State<KanbanBoardScreen> {
  final _taskService = TaskService();
  List<Task> _tasks = [];
  RealtimeChannel? _channel;
  bool _loading = true;
  String? _loadError;
  String? get _currentUserId => Supabase.instance.client.auth.currentUser?.id;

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

    // Live sync: any teammate's drag-and-drop or edit on this board
    // arrives here instantly via a Postgres changefeed subscription.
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
    if (task.status == newStatus) return;
    // Optimistic local update; the Realtime event that follows is a no-op
    // confirmation (or corrects us if another user changed it first).
    setState(() {
      _tasks = _tasks.map((t) => t.id == task.id ? t.copyWith(status: newStatus) : t).toList();
    });
    try {
      await _taskService.moveTask(task, newStatus);
    } catch (e) {
      if (!mounted) return;
      await _load();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update task: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.project.name)),
      floatingActionButton: widget.currentUserRole.canManageProjects
          ? FloatingActionButton.extended(
        onPressed: () async {
          final created = await showDialog<bool>(
            context: context,
            builder: (_) => CreateTaskDialog(
              organizationId: widget.project.organizationId,
              projectId: widget.project.id,
              orgMembers: widget.orgMembers,
            ),
          );
          if (created == true) _load();
        },
        icon: const Icon(Icons.add),
        label: const Text('New Task'),
      )
          : null,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
              ? Center(child: Text('Could not load tasks: $_loadError'))
          : Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  for (final status in TaskStatus.values) ...[
                    KanbanColumn(
                      status: status,
                      tasks: _byStatus(status),
                      onTaskDropped: _onDrop,
                      canDragTask: (task) =>
                          widget.currentUserRole.canManageProjects ||
                          (task.assignedTo != null && task.assignedTo == _currentUserId),
                    ),
                    if (status != TaskStatus.values.last) const SizedBox(width: 12),
                  ],
                ],
              ),
            ),
    );
  }
}
