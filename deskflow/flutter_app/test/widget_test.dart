import 'package:flutter_test/flutter_test.dart';
import 'package:deskflow/core/constants.dart';
import 'package:deskflow/core/theme.dart';

void main() {
  group('DeskFlow foundation', () {
    test('task status database values remain stable', () {
      expect(TaskStatus.todo.dbValue, 'todo');
      expect(TaskStatus.inProgress.dbValue, 'in_progress');
      expect(TaskStatus.inReview.dbValue, 'in_review');
      expect(TaskStatus.done.dbValue, 'done');
    });

    test('user role permissions remain consistent', () {
      expect(UserRole.admin.canManageTeam, isTrue);
      expect(UserRole.manager.canManageProjects, isTrue);
      expect(UserRole.employee.canManageProjects, isFalse);
      expect(UserRole.employee.canManageCompanySettings, isFalse);
    });

    test('application theme is configured', () {
      expect(AppTheme.light, isNotNull);
      expect(AppTheme.light.useMaterial3, isTrue);
    });
  });
}
