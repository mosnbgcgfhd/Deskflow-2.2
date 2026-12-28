import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/app_locale_controller.dart';
import '../../services/auth_service.dart';
import '../dashboard/dashboard_screen.dart';

class CreateOrganizationScreen extends StatefulWidget {
  const CreateOrganizationScreen({super.key});
  @override
  State<CreateOrganizationScreen> createState() => _CreateOrganizationScreenState();
}

class _CreateOrganizationScreenState extends State<CreateOrganizationScreen> {
  final _authService = AuthService();
  final _client = Supabase.instance.client;
  final _org = TextEditingController();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false, _obscurePassword = true;
  String? _error;
  bool get _alreadySignedIn => _client.auth.currentSession != null;

  Future<void> _create() async {
    final ar = appLocaleController.isArabic;
    setState(() { _loading = true; _error = null; });
    try {
      if (_org.text.trim().isEmpty || _name.text.trim().isEmpty) {
        throw ArgumentError(ar
            ? 'أدخل اسم المؤسسة واسمك بالكامل.'
            : 'Enter your organization name and full name.');
      }

      if (!_alreadySignedIn) {
        final result = await _client.auth.signUp(
          email: _email.text.trim(),
          password: _password.text,
        );
        if (result.session == null) {
          if (!mounted) return;
          await showDialog(
            context: context,
            builder: (_) => AlertDialog(
              title: Text(ar ? 'تأكيد البريد الإلكتروني' : 'Confirm your email'),
              content: Text(ar
                  ? 'أرسلنا إليك رابط تأكيد. أكد بريدك الإلكتروني، ثم سجّل الدخول لإكمال إنشاء المؤسسة.'
                  : 'We sent a confirmation link. Confirm your email, then sign in to finish creating your organization.'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(ar ? 'حسنًا' : 'OK'),
                ),
              ],
            ),
          );
          if (mounted) Navigator.pop(context);
          return;
        }
      }

      await _authService.createOrganizationAndAdmin(
        orgName: _org.text.trim(),
        fullName: _name.text.trim(),
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const DashboardScreen()),
      );
    } catch (_) {
      if (mounted) {
        setState(() => _error = ar
            ? 'تعذر إنشاء المؤسسة. راجع البيانات وحاول مرة أخرى.'
            : 'Could not create the organization. Check the details and try again.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _org.dispose();
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ar = appLocaleController.isArabic;
    return Scaffold(
      appBar: AppBar(title: Text(ar ? 'إنشاء مؤسسة' : 'Create Organization')),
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
                        ar ? 'أنشئ مساحة العمل الخاصة بك' : 'Create your workspace',
                        style: Theme.of(context).textTheme.titleLarge,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      TextField(
                        controller: _org,
                        decoration: InputDecoration(
                          labelText: ar ? 'اسم المؤسسة' : 'Company name',
                        ),
                      ),
                      const SizedBox(height: 12),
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
                            labelText: ar ? 'البريد الإلكتروني' : 'Email',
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
                          style: const TextStyle(color: Colors.red, fontSize: 13),
                          textAlign: TextAlign.center,
                        ),
                      ],
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _loading ? null : _create,
                          child: _loading
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(ar ? 'إنشاء المؤسسة' : 'Create Organization'),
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
