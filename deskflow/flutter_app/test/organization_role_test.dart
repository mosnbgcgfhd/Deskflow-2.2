import 'package:flutter_test/flutter_test.dart';
import 'package:deskflow/models/organization_role.dart';

void main() {
  test('OrganizationRole maps database role and permissions', () {
    final role = OrganizationRole.fromMap({
      'id': 'role-1',
      'organization_id': 'org-1',
      'name': 'Project Coordinator',
      'slug': 'custom_project_coordinator',
      'description': 'Coordinates projects',
      'is_system': false,
      'is_active': true,
    }, permissions: {'projects.view', 'tasks.assign'});

    expect(role.name, 'Project Coordinator');
    expect(role.isSystem, isFalse);
    expect(role.isActive, isTrue);
    expect(role.permissions, containsAll({'projects.view', 'tasks.assign'}));
  });

  test('PermissionDefinition maps catalog labels', () {
    final permission = PermissionDefinition.fromMap({
      'key': 'files.delete_own',
      'module': 'files',
      'label': 'Delete own files',
      'description': 'Delete files uploaded by the current user',
    });
    expect(permission.key, 'files.delete_own');
    expect(permission.module, 'files');
    expect(permission.label, 'Delete own files');
  });
}
