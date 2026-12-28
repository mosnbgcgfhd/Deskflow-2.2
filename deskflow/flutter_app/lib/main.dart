import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/constants.dart';
import 'core/theme.dart';
import 'core/app_locale_controller.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/create_organization_screen.dart';
import 'screens/auth/join_organization_screen.dart';
import 'screens/dashboard/dashboard_screen.dart';
import 'services/auth_service.dart';
import 'services/app_close_listener.dart'
    if (dart.library.html) 'services/app_close_listener_web.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: SupabaseConfig.url,
    anonKey: SupabaseConfig.anonKey,
  );

  await appLocaleController.load();

  if (Supabase.instance.client.auth.currentSession != null) {
    unawaited(_setPresenceSafely('online'));
  }

  registerAppCloseListener(() {
    final id = Supabase.instance.client.auth.currentUser?.id;
    if (id != null) {
      Supabase.instance.client
          .from('profiles')
          .update({'presence': 'offline'})
          .eq('id', id);
    }
  });

  runApp(const DeskFlowApp());
}

Future<void> _setPresenceSafely(String status) async {
  try {
    await AuthService().setPresence(status);
  } catch (error, stackTrace) {
    debugPrint('DeskFlow presence update failed: $error\n$stackTrace');
  }
}

class DeskFlowApp extends StatelessWidget {
  const DeskFlowApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appLocaleController,
      builder: (context, _) => MaterialApp(
        title: 'DeskFlow',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        locale: appLocaleController.locale,
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const _RootRouter(),
      ),
    );
  }
}

class _RootRouter extends StatefulWidget {
  const _RootRouter();

  @override
  State<_RootRouter> createState() => _RootRouterState();
}

class _RootRouterState extends State<_RootRouter> {
  late Future<Widget> _destination;

  @override
  void initState() {
    super.initState();
    _destination = _resolve();
  }

  Future<Widget> _resolve() async {
    final session = Supabase.instance.client.auth.currentSession;
    if (session == null) return const LoginScreen();

    await appLocaleController.load();

    try {
      await Supabase.instance.client
          .from('profiles')
          .select('id')
          .eq('id', session.user.id)
          .single();
      return const DashboardScreen();
    } on PostgrestException catch (error) {
      if (error.code == 'PGRST116') {
        final email = session.user.email?.toLowerCase();
        if (email != null) {
          final invite = await Supabase.instance.client
              .from('invites')
              .select('id')
              .ilike('email', email)
              .gt('expires_at', DateTime.now().toUtc().toIso8601String())
              .limit(1)
              .maybeSingle();
          if (invite != null) return const JoinOrganizationScreen();
        }
        return const CreateOrganizationScreen();
      }
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Widget>(
      future: _destination,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.cloud_off, size: 40),
                      const SizedBox(height: 16),
                      const Text(
                        'Could not load your DeskFlow workspace',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      Text(snapshot.error.toString(), textAlign: TextAlign.center),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: () => setState(() => _destination = _resolve()),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        return snapshot.data!;
      },
    );
  }
}
