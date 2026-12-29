import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme.dart';
import '../../core/app_locale_controller.dart';
import '../../models/activity_item.dart';
import '../../models/profile.dart';
import '../../services/activity_service.dart';
import '../../services/auth_service.dart';
import '../../services/member_service.dart';
import '../../services/permission_service.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/stat_card.dart';
import '../projects/projects_screen.dart';
import '../team/team_screen.dart';
import '../documents/documents_screen.dart';
import '../activity/activity_log_screen.dart';
import '../reports/reports_screen.dart';
import '../ai/deskflow_ai_screen.dart';
import '../connectors/connectors_screen.dart';
import '../settings/settings_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _authService = AuthService();
  final _activityService = ActivityService();
  final _memberService = MemberService();
  final _permissionService = PermissionService();
  final _client = Supabase.instance.client;
  Set<String> _permissions = {};

  Profile? _profile;
  List<Profile> _orgMembers = [];
  Map<String, String> _nameMap = {};
  List<ActivityItem> _activity = [];
  RealtimeChannel? _activityChannel;
  String _route = 'dashboard';

  int _projectCount = 0;
  int _taskCount = 0;
  int _overdueCount = 0;

  bool _loading = true;
  String? _loadError;
  bool get _ar => appLocaleController.isArabic;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _loadError = null;
      });
    }
    try {
      await appLocaleController.load();
      final profile = await _authService.fetchMyProfile();
      final permissions = await _permissionService.fetchMyPermissions(roleId: profile.roleId);
      final members = permissions.contains('team.view')
          ? await _memberService.fetchOrgMembers()
          : <Profile>[];
      final nameMap = {for (final m in members) m.id: m.fullName};
      final canReadActivity = canOpenRoute('activity', permissions);
      final activity = canReadActivity
          ? await _activityService.fetchRecent()
          : <ActivityItem>[];

      final projectsRes = await _client
          .from('projects').select('id')
          .eq('organization_id', profile.organizationId)
          .count(CountOption.exact);
      final tasksRes = await _client
          .from('tasks').select('id')
          .eq('organization_id', profile.organizationId)
          .count(CountOption.exact);
      final overdueRes = await _client
          .from('tasks').select('id')
          .eq('organization_id', profile.organizationId)
          .neq('status', 'done')
          .lt('due_date', DateTime.now().toIso8601String().substring(0, 10))
          .count(CountOption.exact);

      if (!mounted) return;
      setState(() {
        _profile = profile;
        _permissions = permissions;
        _orgMembers = members;
        _nameMap = nameMap;
        _activity = activity;
        _projectCount = projectsRes.count;
        _taskCount = tasksRes.count;
        _overdueCount = overdueRes.count;
        _loading = false;
      });

      await _activityChannel?.unsubscribe();
      _activityChannel = !canReadActivity ? null : _activityService.subscribeToOrgActivity(
        profile.organizationId,
        (item) {
          if (!mounted) return;
          setState(() {
            _activity = [item, ..._activity.where((existing) => existing.id != item.id)]
                .take(100).toList();
          });
        },
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e.toString();
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _activityChannel?.unsubscribe();
    super.dispose();
  }

  String get _routeTitle {
    switch (_route) {
      case 'projects': return _ar ? 'المشروعات' : 'Projects';
      case 'team': return _ar ? 'الفريق' : 'Team';
      case 'documents': return _ar ? 'المستندات' : 'Documents';
      case 'activity': return _ar ? 'سجل النشاط' : 'Activity';
      case 'reports': return _ar ? 'التقارير' : 'Reports';
      case 'ai': return 'DeskFlow AI';
      case 'connectors': return _ar ? 'الربط الخارجي' : 'Connectors';
      case 'settings': return _ar ? 'الإعدادات' : 'Settings';
      default: return _ar ? 'لوحة التحكم' : 'Dashboard';
    }
  }

  Widget _bodyFor(String route) {
    final profile = _profile!;
    switch (route) {
      case 'projects':
        return ProjectsScreen(
          organizationId: profile.organizationId,
          orgMembers: _orgMembers,
          permissions: _permissions,
        );
      case 'team':
        return TeamScreen(permissions: _permissions);
      case 'documents':
        return DocumentsScreen(organizationId: profile.organizationId, permissions: _permissions);
      case 'activity':
        return ActivityLogScreen(nameMap: _nameMap);
      case 'reports':
        return ReportsScreen(organizationId: profile.organizationId, orgMembers: _orgMembers);
      case 'ai':
        return const DeskFlowAiScreen();
      case 'connectors':
        return const ConnectorsScreen();
      case 'settings':
        return const SettingsScreen();
      default:
        return _dashboardBody();
    }
  }

  Widget _dashboardBody() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _ar ? 'مرحبًا ${_profile!.fullName}' : 'Welcome, ${_profile!.fullName}',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 6),
          Text(
            _ar ? 'إليك ملخص مساحة العمل الخاصة بك.' : 'Here is your workspace overview.',
            style: const TextStyle(color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, constraints) => GridView.count(
              crossAxisCount: constraints.maxWidth < 560 ? 2 : 4,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: constraints.maxWidth < 560 ? 1.8 : 2.1,
              children: [
                StatCard(label: _ar ? 'المشروعات' : 'Projects', value: '$_projectCount', icon: Icons.folder_outlined),
                StatCard(label: _ar ? 'المهام' : 'Tasks', value: '$_taskCount', icon: Icons.check_circle_outline),
                StatCard(label: _ar ? 'الأعضاء' : 'Members', value: '${_orgMembers.length}', icon: Icons.people_outline, accent: AppTheme.success),
                StatCard(label: _ar ? 'متأخرة' : 'Overdue', value: '$_overdueCount', icon: Icons.warning_amber_outlined, accent: AppTheme.danger),
              ],
            ),
          ),
          const SizedBox(height: 28),
          Text(
            _ar ? 'آخر الأنشطة' : 'Recent activity',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: _activity.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        _ar ? 'لا توجد أنشطة حتى الآن.' : 'No activity yet.',
                        style: const TextStyle(color: AppTheme.textSecondary),
                      ),
                    )
                  : Column(
                      children: _activity.take(10).map((a) => ListTile(
                        dense: true,
                        leading: const Icon(Icons.circle, size: 8, color: AppTheme.primary),
                        title: Text(a.describe(_nameMap[a.actorId] ?? 'Someone')),
                        trailing: Text(
                          '${a.createdAt.hour.toString().padLeft(2, '0')}:${a.createdAt.minute.toString().padLeft(2, '0')}',
                          style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                        ),
                      )).toList(),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_loadError != null || _profile == null) {
      return Scaffold(
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.cloud_off, size: 40),
                  const SizedBox(height: 12),
                  Text(
                    _ar ? 'تعذر تحميل مساحة العمل' : 'Could not load your workspace',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Text(_loadError ?? (_ar ? 'لم يتم العثور على ملفك الشخصي.' : 'Your profile could not be found.')),
                  const SizedBox(height: 16),
                  ElevatedButton(onPressed: _load, child: Text(_ar ? 'إعادة المحاولة' : 'Retry')),
                  TextButton(
                    onPressed: () async {
                      await _authService.signOut();
                      if (!mounted) return;
                      Navigator.of(context).pushNamedAndRemoveUntil('/', (_) => false);
                    },
                    child: Text(_ar ? 'تسجيل الخروج' : 'Sign out'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return AppShell(
      currentRoute: _route,
      title: _routeTitle,
      permissions: _permissions,
      onNavigate: (route) {
        if (canOpenRoute(route, _permissions)) setState(() => _route = route);
      },
      child: _bodyFor(_route),
    );
  }
}
