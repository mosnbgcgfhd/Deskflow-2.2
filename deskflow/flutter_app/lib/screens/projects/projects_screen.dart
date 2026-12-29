import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../core/app_locale_controller.dart';
import '../../models/profile.dart';
import '../../models/project.dart';
import '../../services/project_service.dart';
import '../tasks/kanban_board_screen.dart';

class ProjectsScreen extends StatefulWidget {
  final String organizationId;
  final List<Profile> orgMembers;
  final Set<String> permissions;
  const ProjectsScreen({
    super.key,
    required this.organizationId,
    required this.orgMembers,
    required this.permissions,
  });

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  final _service = ProjectService();
  List<Project> _projects = [];
  bool _loading = true;
  bool get _ar => appLocaleController.isArabic;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final projects = await _service.fetchProjects();
      if (!mounted) return;
      setState(() {
        _projects = projects;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${_ar ? 'تعذر تحميل المشروعات' : 'Could not load projects'}: $e')),
      );
    }
  }

  Future<void> _createProjectDialog() async {
    final nameController = TextEditingController();
    final descController = TextEditingController();
    String? error;
    bool saving = false;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(_ar ? 'مشروع جديد' : 'New Project'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameController, decoration: InputDecoration(labelText: _ar ? 'اسم المشروع' : 'Name')),
              const SizedBox(height: 10),
              TextField(controller: descController, decoration: InputDecoration(labelText: _ar ? 'الوصف' : 'Description')),
              if (error != null) ...[
                const SizedBox(height: 10),
                Text(error!, style: const TextStyle(color: Colors.red, fontSize: 13)),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: Text(_ar ? 'إلغاء' : 'Cancel')),
            ElevatedButton(
              onPressed: saving ? null : () async {
                if (nameController.text.trim().isEmpty) {
                  setDialogState(() => error = _ar ? 'اسم المشروع مطلوب' : 'Project name is required');
                  return;
                }
                setDialogState(() => saving = true);
                try {
                  await _service.createProject(
                    organizationId: widget.organizationId,
                    name: nameController.text.trim(),
                    description: descController.text.trim(),
                  );
                  if (context.mounted) Navigator.pop(context);
                } catch (e) {
                  setDialogState(() {
                    error = '${_ar ? 'تعذر إنشاء المشروع' : 'Could not create project'}: $e';
                    saving = false;
                  });
                }
              },
              child: Text(_ar ? 'إنشاء' : 'Create'),
            ),
          ],
        ),
      ),
    );
    nameController.dispose();
    descController.dispose();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                _ar ? 'المشروعات' : 'Projects',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const Spacer(),
              if (widget.permissions.contains('projects.create'))
                ElevatedButton.icon(
                  onPressed: _createProjectDialog,
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(_ar ? 'مشروع جديد' : 'New Project'),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Expanded(
            child: _projects.isEmpty
                ? Center(child: Text(_ar ? 'لا توجد مشروعات حتى الآن.' : 'No projects yet.', style: const TextStyle(color: AppTheme.textSecondary)))
                : GridView.extent(
                    maxCrossAxisExtent: 380,
                    childAspectRatio: 2.15,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 14,
                    children: _projects.map((project) => Card(
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: !widget.permissions.contains('tasks.view') ? null : () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => KanbanBoardScreen(
                            project: project,
                            orgMembers: widget.orgMembers,
                            permissions: widget.permissions,
                          ),
                        )),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.folder_outlined, color: AppTheme.primary),
                                  const SizedBox(width: 8),
                                  Expanded(child: Text(project.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
                                  const Icon(Icons.arrow_forward_ios, size: 13, color: AppTheme.textSecondary),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Expanded(
                                child: Text(
                                  project.description ?? '',
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13, height: 1.4),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )).toList(),
                  ),
          ),
        ],
      ),
    );
  }
}
