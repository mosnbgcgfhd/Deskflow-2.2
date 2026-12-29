import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/organization_role.dart';

class RoleService {
  final SupabaseClient _client = Supabase.instance.client;

  Future<List<PermissionDefinition>> fetchPermissionCatalog() async {
    final rows = await _client.from('permission_catalog').select('key,module,label,description').order('module').order('key');
    return (rows as List).map((r) => PermissionDefinition.fromMap(r)).toList();
  }

  Future<List<OrganizationRole>> fetchRoles({bool includeInactive = false}) async {
    var query = _client.from('organization_roles').select('id,organization_id,name,slug,description,is_system,is_active');
    if (!includeInactive) query = query.eq('is_active', true);
    final rows = await query.order('is_system', ascending: false).order('name');
    final roleRows = (rows as List).cast<Map<String, dynamic>>();
    if (roleRows.isEmpty) return [];
    final ids = roleRows.map((r) => r['id'] as String).toList();
    final grants = await _client.from('role_permissions').select('role_id,permission_key').inFilter('role_id', ids);
    final byRole = <String, Set<String>>{};
    for (final grant in grants as List) {
      (byRole[grant['role_id'] as String] ??= <String>{}).add(grant['permission_key'] as String);
    }
    return roleRows.map((r) => OrganizationRole.fromMap(r, permissions: byRole[r['id']] ?? const {})).toList();
  }

  Future<void> createCustomRole({required String name, required String description, required Set<String> permissions}) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty || cleanName.length > 60) throw ArgumentError('Role name must be 1–60 characters.');
    await _client.rpc('save_custom_role', params: {
      'p_role_id': null,
      'p_name': cleanName,
      'p_description': description.trim(),
      'p_permissions': permissions.where((p) => p != 'org.settings.manage').toList(),
    });
  }

  Future<void> updateCustomRole({required OrganizationRole role, required String name, required String description, required Set<String> permissions}) async {
    if (role.isSystem) throw StateError('Built-in roles are protected.');
    final cleanName = name.trim();
    if (cleanName.isEmpty || cleanName.length > 60) throw ArgumentError('Role name must be 1–60 characters.');
    await _client.rpc('save_custom_role', params: {
      'p_role_id': role.id,
      'p_name': cleanName,
      'p_description': description.trim(),
      'p_permissions': permissions.where((p) => p != 'org.settings.manage').toList(),
    });
  }

  Future<void> deactivateCustomRole(OrganizationRole role) async {
    if (role.isSystem) throw StateError('Built-in roles cannot be deleted.');
    await _client.rpc('deactivate_custom_role', params: {'p_role_id': role.id});
  }

  Future<Map<String, String>> fetchRoleNames() async {
    final rows = await _client.from('organization_roles').select('id,name').eq('is_active', true);
    return {for (final row in rows as List) row['id'] as String: row['name'] as String};
  }
}
