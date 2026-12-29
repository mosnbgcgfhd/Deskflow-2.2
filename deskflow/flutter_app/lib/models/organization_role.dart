class OrganizationRole {
  final String id;
  final String organizationId;
  final String name;
  final String slug;
  final String? description;
  final bool isSystem;
  final bool isActive;
  final Set<String> permissions;

  const OrganizationRole({
    required this.id,
    required this.organizationId,
    required this.name,
    required this.slug,
    this.description,
    required this.isSystem,
    required this.isActive,
    this.permissions = const {},
  });

  factory OrganizationRole.fromMap(Map<String, dynamic> map, {Set<String> permissions = const {}}) => OrganizationRole(
    id: map['id'] as String,
    organizationId: map['organization_id'] as String,
    name: map['name'] as String,
    slug: map['slug'] as String,
    description: map['description'] as String?,
    isSystem: map['is_system'] as bool? ?? false,
    isActive: map['is_active'] as bool? ?? true,
    permissions: permissions,
  );
}

class PermissionDefinition {
  final String key;
  final String module;
  final String label;
  final String description;
  const PermissionDefinition({required this.key, required this.module, required this.label, required this.description});

  factory PermissionDefinition.fromMap(Map<String, dynamic> map) => PermissionDefinition(
    key: map['key'] as String,
    module: map['module'] as String? ?? 'other',
    label: map['label'] as String? ?? map['key'] as String,
    description: map['description'] as String? ?? '',
  );
}
