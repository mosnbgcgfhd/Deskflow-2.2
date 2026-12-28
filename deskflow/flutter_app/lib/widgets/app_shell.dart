import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../core/constants.dart';
import '../services/auth_service.dart';
import '../screens/auth/login_screen.dart';
import 'notification_bell.dart';

/// Shared responsive navigation shell for desktop and compact screens.
class AppShell extends StatelessWidget {
  final Widget child;
  final String currentRoute;
  final String title;
  final UserRole currentUserRole;
  final void Function(String route) onNavigate;

  const AppShell({
    super.key,
    required this.child,
    required this.currentRoute,
    required this.onNavigate,
    required this.currentUserRole,
    this.title = '',
  });

  static const _items = [
    ('dashboard', Icons.dashboard_outlined, 'Dashboard'),
    ('projects', Icons.folder_outlined, 'Projects'),
    ('team', Icons.people_outline, 'Team'),
    ('documents', Icons.description_outlined, 'Documents'),
    ('activity', Icons.history, 'Activity'),
    ('reports', Icons.bar_chart_outlined, 'Reports'),
  ];

  Widget _navigation(BuildContext context, {bool inDrawer = false}) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.all(20),
            child: Text('DeskFlow',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ),
          for (final item in _items.where((item) => item.$1 != 'reports' || currentUserRole.canViewReports))
            ListTile(
              leading: Icon(item.$2, size: 20),
              title: Text(item.$3),
              selected: currentRoute == item.$1,
              selectedTileColor: AppTheme.primary.withValues(alpha: 0.08),
              onTap: () {
                if (inDrawer) Navigator.of(context).pop();
                onNavigate(item.$1);
              },
            ),
          const Spacer(),
          ListTile(
            leading: const Icon(Icons.logout, size: 20),
            title: const Text('Sign out'),
            onTap: () async {
              await AuthService().signOut();
              if (!context.mounted) return;
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (route) => false,
              );
            },
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 760;
        if (compact) {
          return Scaffold(
            appBar: AppBar(
              title: Text(title),
              actions: const [Padding(
                padding: EdgeInsetsDirectional.only(end: 12),
                child: NotificationBell(),
              )],
            ),
            drawer: Drawer(
              child: ColoredBox(
                color: AppTheme.surface,
                child: _navigation(context, inDrawer: true),
              ),
            ),
            body: child,
          );
        }

        return Scaffold(
          body: Row(
            children: [
              SizedBox(
                width: 220,
                child: ColoredBox(
                  color: AppTheme.surface,
                  child: _navigation(context),
                ),
              ),
              Expanded(
                child: Column(
                  children: [
                    Container(
                      height: 56,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      decoration: const BoxDecoration(
                        color: AppTheme.surface,
                        border: Border(bottom: BorderSide(color: Color(0xFFE5E7EB))),
                      ),
                      child: Row(
                        children: [
                          Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                          const Spacer(),
                          const NotificationBell(),
                        ],
                      ),
                    ),
                    Expanded(child: child),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
