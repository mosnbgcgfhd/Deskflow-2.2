import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../dashboard/dashboard_screen.dart';
import '../../services/auth_service.dart';
import '../../core/theme.dart';

class JoinOrganizationScreen extends StatefulWidget {
  const JoinOrganizationScreen({super.key});

  @override
  State<JoinOrganizationScreen> createState() => _JoinOrganizationScreenState();
}

class _JoinOrganizationScreenState extends State<JoinOrganizationScreen> {
  final _client = Supabase.instance.client;
  final _authService = AuthService();
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _loading = false;
  String? _error;

  bool get _alreadySignedIn => _client.auth.currentSession != null;

  Future<void> _join() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final fullName = _fullNameController.text.trim();
      if (fullName.isEmpty) {
        throw ArgumentError('Enter your full name.');
      }
      if (!_alreadySignedIn) {
        final signUp = await _client.auth.signUp(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );

        // If confirmation is enabled, the user can confirm, sign in, and return here.
        if (signUp.session == null || _client.auth.currentUser == null) {
          throw Exception(
            'Confirm your email, sign in, then open “Have an invite? Join your organization” again.',
          );
        }
      }

      await _authService.acceptOrganizationInvite(fullName: fullName);
      try {
        await _client.from('profiles').update({'presence': 'online'}).eq(
          'id',
          _client.auth.currentUser!.id,
        );
      } catch (_) {
        // Presence is best-effort; joining must remain successful.
      }

      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const DashboardScreen()),
      );
    } catch (e) {
      setState(() => _error = 'Could not join: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Join Organization')),
      body: Center(
        child: SizedBox(
          width: 400,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                      controller: _fullNameController,
                      decoration: const InputDecoration(labelText: 'Your full name')),
                  const SizedBox(height: 14),
                  if (!_alreadySignedIn) ...[
                    TextField(
                      controller: _emailController,
                      decoration: const InputDecoration(
                          labelText: 'Email (the one you were invited with)'),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _passwordController,
                      obscureText: true,
                      decoration: const InputDecoration(labelText: 'Password'),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: const TextStyle(color: AppTheme.danger, fontSize: 13)),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _loading ? null : _join,
                      child: _loading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Text('Join Organization'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
