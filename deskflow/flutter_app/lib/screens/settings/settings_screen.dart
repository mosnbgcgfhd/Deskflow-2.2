import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/app_locale_controller.dart';
import '../../core/app_theme_controller.dart';
import '../../core/theme.dart';
import '../../widgets/ai_model_picker.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}
class _SettingsScreenState extends State<SettingsScreen> {
  final _password = TextEditingController();
  bool _loading = true, _savingPassword = false, _obscure = true;
  String? _defaultAiModel;
  bool _savingAiModel = false;
  Map<String, bool> _notifications = {
    'task_updates': true, 'project_updates': true,
    'team_updates': true, 'ai_updates': true,
  };
  bool get _ar => appLocaleController.isArabic;

  @override
  void initState() { super.initState(); _loadPreferences(); }

  Future<void> _loadPreferences() async {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) return;
      final row = await Supabase.instance.client.from('user_preferences')
          .select('notification_preferences, default_ai_model').eq('user_id', user.id).maybeSingle();
      final raw = row?['notification_preferences'];
      if (mounted) _defaultAiModel = row?['default_ai_model']?.toString();
      if (raw is Map && mounted) {
        setState(() => _notifications = {
          for (final key in ['task_updates','project_updates','team_updates','ai_updates'])
            key: raw[key] == true,
        });
      }
    } catch (e) { debugPrint('Settings preference load failed: $e'); }
    finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _saveNotification(String key, bool value) async {
    final next = {..._notifications, key: value};
    setState(() => _notifications = next);
    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser!;
      final profile = await client.from('profiles').select('organization_id')
          .eq('id', user.id).single();
      await client.from('user_preferences').upsert({
        'user_id': user.id, 'organization_id': profile['organization_id'],
        'notification_preferences': next,
        'default_ai_model': _defaultAiModel,
      }, onConflict: 'user_id');
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${_ar ? "تعذر حفظ التفضيل" : "Could not save preference"}: $e')));
      _loadPreferences();
    }
  }

  Future<void> _saveDefaultAiModel(String model) async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return;
    final previous = _defaultAiModel;
    setState(() { _defaultAiModel = model; _savingAiModel = true; });
    try {
      final profile = await client.from('profiles').select('organization_id')
          .eq('id', user.id).single();
      await client.from('user_preferences').upsert({
        'user_id': user.id,
        'organization_id': profile['organization_id'],
        'default_ai_model': model,
        'notification_preferences': _notifications,
      }, onConflict: 'user_id');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_ar ? 'تم حفظ النموذج الافتراضي' : 'Default AI model saved')));
      }
    } catch (e) {
      if (mounted) {
        setState(() => _defaultAiModel = previous);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('${_ar ? "تعذر حفظ النموذج" : "Could not save model"}: $e')));
      }
    } finally {
      if (mounted) setState(() => _savingAiModel = false);
    }
  }

  Future<void> _changePassword() async {
    final value = _password.text;
    if (value.length < 8) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_ar ? 'كلمة المرور يجب ألا تقل عن 8 أحرف' : 'Password must be at least 8 characters')));
      return;
    }
    setState(() => _savingPassword = true);
    try {
      await Supabase.instance.client.auth.updateUser(UserAttributes(password: value));
      _password.clear();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_ar ? 'تم تحديث كلمة المرور' : 'Password updated')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('${_ar ? "تعذر تحديث كلمة المرور" : "Password update failed"}: $e')));
    } finally { if (mounted) setState(() => _savingPassword = false); }
  }

  @override
  void dispose() { _password.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([appLocaleController, appThemeController]),
    builder: (context, _) {
      final user = Supabase.instance.client.auth.currentUser;
      return ListView(padding: const EdgeInsets.all(20), children: [
        Text(_ar ? 'الإعدادات' : 'Settings', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 6),
        Text(_ar ? 'خصص مساحة عملك بالطريقة التي تناسبك' : 'Make your workspace work the way you do',
          style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 20),
        _section(_ar ? 'التفضيلات' : 'Preferences', [
          ListTile(leading: const Icon(Icons.language, color: AppTheme.primary),
            title: Text(_ar ? 'لغة التطبيق' : 'App language'),
            subtitle: Text(_ar ? 'العربية / الإنجليزية' : 'Arabic / English'),
            trailing: DropdownButton<String>(
              value: appLocaleController.locale.languageCode,
              items: const [DropdownMenuItem(value:'ar', child:Text('العربية')),
                DropdownMenuItem(value:'en', child:Text('English'))],
              onChanged: (v) async { if (v != null) await appLocaleController.setLanguage(v); })),
          const Divider(height: 1),
          ListTile(leading: const Icon(Icons.palette_outlined, color: AppTheme.primary),
            title: Text(_ar ? 'المظهر' : 'Appearance'),
            subtitle: Text(_ar ? 'فاتح أو داكن أو حسب الجهاز' : 'Light, dark, or follow device'),
            trailing: DropdownButton<String>(
              value: appThemeController.preference,
              items: [
                DropdownMenuItem(value:'system', child:Text(_ar ? 'تلقائي' : 'System')),
                DropdownMenuItem(value:'light', child:Text(_ar ? 'فاتح' : 'Light')),
                DropdownMenuItem(value:'dark', child:Text(_ar ? 'داكن' : 'Dark')),
              ],
              onChanged: (v) async { if (v != null) await appThemeController.setTheme(v); })),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_ar ? 'النموذج الافتراضي لـ DeskFlow AI' : 'Default DeskFlow AI model',
                style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              AiModelPicker(
                value: _defaultAiModel,
                label: _ar ? 'اختر النموذج' : 'Select model',
                onChanged: _savingAiModel ? (_) {} : _saveDefaultAiModel,
              ),
              if (_savingAiModel)
                const Padding(padding: EdgeInsets.only(top: 8),
                  child: LinearProgressIndicator()),
              const SizedBox(height: 4),
              Text(_ar
                ? 'يُستخدم هذا النموذج تلقائيًا في محادثات AI الجديدة.'
                : 'Used automatically for new AI conversations.',
                style: Theme.of(context).textTheme.bodySmall),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        _section(_ar ? 'الإشعارات' : 'Notifications', [
          if (_loading) const Padding(padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator())),
          _notificationSwitch('task_updates', _ar ? 'تحديثات المهام' : 'Task updates'),
          _notificationSwitch('project_updates', _ar ? 'تحديثات المشروعات' : 'Project updates'),
          _notificationSwitch('team_updates', _ar ? 'تحديثات الفريق' : 'Team updates'),
          _notificationSwitch('ai_updates', _ar ? 'تنبيهات المساعد الذكي' : 'AI updates'),
        ]),
        const SizedBox(height: 14),
        _section(_ar ? 'الحساب والأمان' : 'Account & security', [
          ListTile(leading: const Icon(Icons.account_circle_outlined),
            title: Text(user?.email ?? ''), subtitle: Text(_ar ? 'البريد الإلكتروني للحساب' : 'Account email')),
          Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_ar ? 'تغيير كلمة المرور' : 'Change password',
                style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              TextField(controller: _password, obscureText: _obscure,
                decoration: InputDecoration(
                  labelText: _ar ? 'كلمة المرور الجديدة' : 'New password',
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined)))),
              const SizedBox(height: 10),
              Align(alignment: AlignmentDirectional.centerEnd,
                child: FilledButton.icon(
                  onPressed: _savingPassword ? null : _changePassword,
                  icon: const Icon(Icons.lock_reset),
                  label: Text(_ar ? 'تحديث كلمة المرور' : 'Update password'))),
            ])),
        ]),
        const SizedBox(height: 14),
        _section(_ar ? 'حول DeskFlow' : 'About DeskFlow', [
          ListTile(leading: const Icon(Icons.info_outline),
            title: const Text('DeskFlow Enterprise'),
            subtitle: const Text('Version 2.4')),
        ]),
      ]);
    });

  Widget _section(String title, List<Widget> children) => Card(
    child: Padding(padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
          child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800))),
        ...children,
      ])));

  Widget _notificationSwitch(String key, String label) => SwitchListTile(
    value: _notifications[key] ?? true, title: Text(label),
    onChanged: (v) => _saveNotification(key, v));
}
