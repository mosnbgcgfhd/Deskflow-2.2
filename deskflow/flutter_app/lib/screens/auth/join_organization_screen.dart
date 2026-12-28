import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/app_locale_controller.dart';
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
  final _auth = AuthService();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false, _obscurePassword = true;
  String? _error;
  bool get _alreadySignedIn => _client.auth.currentSession != null;

  Future<void> _join() async {
    final ar = appLocaleController.isArabic;
    setState(() { _loading = true; _error = null; });
    try {
      if (_name.text.trim().isEmpty) {
        throw ArgumentError(ar ? 'أدخل اسمك بالكامل.' : 'Enter your full name.');
      }

      if (!_alreadySignedIn) {
        final result = await _client.auth.signUp(
          email: _email.text.trim(),
          password: _password.text,
        );
        if (result.session == null || _client.auth.currentUser == null) {
          throw Exception(ar
              ? 'أكد بريدك الإلكتروني ثم سجّل الدخول وافتح شاشة الانضمام مرة أخرى.'
              : 'Confirm your email, sign in, then open the invitation screen again.');
        }
      }

      await _auth.acceptOrganizationInvite(fullName: _name.text.trim());
      try {
        await _client.from('profiles').update({'presence': 'online'})
            .eq('id', _client.auth.currentUser!.id);
      } catch (_) {}

      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const DashboardScreen()),
      );
    } catch (_) {
      if (mounted) {
        setState(() => _error = ar
            ? 'تعذر الانضمام إلى المؤسسة. تأكد من صحة الدعوة وحاول مرة أخرى.'
            : 'Could not join the organization. Check your invitation and try again.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ar = appLocaleController.isArabic;
    return Scaffold(
      appBar: AppBar(title: Text(ar ? 'الانضمام إلى المؤسسة' : 'Join Organization')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        ar ? 'انضم إلى فريقك' : 'Join your team',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 20),
                      TextField(
                        controller: _name,
                        decoration: InputDecoration(
                          labelText: ar ? 'اسمك بالكامل' : 'Your full name',
                        ),
                      ),
                      if (!_alreadySignedIn) ...[
                        const SizedBox(height: 12),
                        TextField(
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          decoration: InputDecoration(
                            labelText: ar ? 'البريد الإلكتروني للدعوة' : 'Invitation email',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _password,
                          obscureText: _obscurePassword,
                          decoration: InputDecoration(
                            labelText: ar ? 'كلمة المرور' : 'Password',
                            suffixIcon: IconButton(
                              tooltip: _obscurePassword
                                  ? (ar ? 'إظهار كلمة المرور' : 'Show password')
                                  : (ar ? 'إخفاء كلمة المرور' : 'Hide password'),
                              onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword,
                              ),
                              icon: Icon(_obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined),
                            ),
                          ),
                        ),
                      ],
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _error!,
                          style: const TextStyle(color: AppTheme.danger, fontSize: 13),
                          textAlign: TextAlign.center,
                        ),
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
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(ar ? 'انضم إلى المؤسسة' : 'Join Organization'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
