import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../core/app_locale_controller.dart';
import '../services/auth_service.dart';
import '../services/permission_service.dart';
import '../screens/auth/login_screen.dart';
import 'notification_bell.dart';

class AppShell extends StatelessWidget {
  final Widget child;
  final String currentRoute;
  final String title;
  final Set<String> permissions;
  final void Function(String route) onNavigate;

  const AppShell({
    super.key,
    required this.child,
    required this.currentRoute,
    required this.onNavigate,
    required this.permissions,
    this.title = '',
  });

  static const _items = [
    ('dashboard', Icons.dashboard_outlined, 'Dashboard'),
    ('projects', Icons.folder_outlined, 'Projects'),
    ('ai', Icons.auto_awesome_outlined, 'DeskFlow AI'),
    ('connectors', Icons.hub_outlined, 'Connectors'),
    ('team', Icons.people_outline, 'Team'),
    ('documents', Icons.description_outlined, 'Documents'),
    ('activity', Icons.history, 'Activity'),
    ('reports', Icons.bar_chart_outlined, 'Reports'),
    ('settings', Icons.settings_outlined, 'Settings'),
  ];

  String _label(String route, String fallback) {
    if (!appLocaleController.isArabic) return fallback;
    switch (route) {
      case 'dashboard': return 'الرئيسية';
      case 'projects': return 'المشروعات';
      case 'ai': return 'المساعد الذكي';
      case 'connectors': return 'الربط الخارجي';
      case 'team': return 'الفريق';
      case 'documents': return 'المستندات';
      case 'activity': return 'النشاط';
      case 'reports': return 'التقارير';
      case 'settings': return 'الإعدادات';
      default: return fallback;
    }
  }

  Widget _navigation(BuildContext context, {bool inDrawer = false}) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.all(20),
            child: Text('DeskFlow', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
          ),
          for (final item in _items.where(
            (item) => canOpenRoute(item.$1, permissions),
          ))
            ListTile(
              leading: Icon(item.$2, size: 20),
              title: Text(_label(item.$1, item.$3)),
              selected: currentRoute == item.$1,
              selectedTileColor: AppTheme.primary.withValues(alpha: 0.08),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              onTap: () {
                if (inDrawer) Navigator.of(context).pop();
                onNavigate(item.$1);
              },
            ),
          const Spacer(),
          ListTile(
            leading: const Icon(Icons.logout, size: 20),
            title: Text(appLocaleController.isArabic ? 'تسجيل الخروج' : 'Sign out'),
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
          final primaryRoutes = ['dashboard', 'projects', 'ai', 'team']
              .where((route) => canOpenRoute(route, permissions))
              .toList();
          final selectedIndex = primaryRoutes.indexOf(currentRoute);
          return Scaffold(
            appBar: AppBar(
              title: Text(title),
              actions: const [
                Padding(
                  padding: EdgeInsetsDirectional.only(end: 12),
                  child: NotificationBell(),
                ),
              ],
            ),
            drawer: Drawer(
              child: ColoredBox(
                color: AppTheme.surface,
                child: _navigation(context, inDrawer: true),
              ),
            ),
            body: child,
            bottomNavigationBar: NavigationBar(
              selectedIndex: selectedIndex < 0 ? 0 : selectedIndex,
              onDestinationSelected: (index) => onNavigate(primaryRoutes[index]),
              destinations: [
                for (final route in primaryRoutes)
                  NavigationDestination(
                    icon: Icon(_items.firstWhere((item) => item.$1 == route).$2),
                    label: route == 'dashboard'
                        ? _label(route, 'Home')
                        : _label(route, route == 'ai' ? 'AI' : _items.firstWhere((item) => item.$1 == route).$3),
                  ),
              ],
            ),
          );
        }

        return Scaffold(
          body: Row(
            children: [
              SizedBox(
                width: 244,
                child: ColoredBox(
                  color: AppTheme.surface,
                  child: _navigation(context),
                ),
              ),
              Expanded(
                child: Column(
                  children: [
                    Container(
                      height: 64,
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      decoration: const BoxDecoration(
                        color: AppTheme.surface,
                        border: Border(bottom: BorderSide(color: AppTheme.border)),
                      ),
                      child: Row(
                        children: [
                          Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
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
