import 'package:supabase_flutter/supabase_flutter.dart';

class PermissionService {
  final SupabaseClient _client = Supabase.instance.client;

  Future<Set<String>> fetchMyPermissions({String? roleId}) async {
    String? resolvedRoleId = roleId;
    if (resolvedRoleId == null) {
      final userId = _client.auth.currentUser?.id;
      if (userId == null) return <String>{};
      final profile = await _client.from('profiles').select('role_id').eq('id', userId).single();
      resolvedRoleId = profile['role_id'] as String?;
    }
    if (resolvedRoleId == null) return <String>{};
    final rows = await _client.from('role_permissions').select('permission_key').eq('role_id', resolvedRoleId);
    return (rows as List).map((row) => row['permission_key'] as String).toSet();
  }
}

/// Which shell routes a permission set may open.
bool canOpenRoute(String route, Set<String> p) => switch (route) {
      'projects' => p.contains('projects.view'),
      'connectors' => p.contains('integrations.view'),
      'team' => p.contains('team.view') || p.contains('team.invite') ||
          p.contains('team.manage_members') || p.contains('team.manage_roles'),
      'documents' => p.contains('files.view') && p.contains('projects.view'),
      'activity' => p.contains('team.view') || p.contains('reports.view'),
      'reports' => p.contains('reports.view'),
      _ => true,
    };
