import 'package:flutter/material.dart';
import '../../core/app_locale_controller.dart';
import '../../core/theme.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appLocaleController,
      builder: (context, _) {
        final ar = appLocaleController.isArabic;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              ar ? 'الإعدادات' : 'Settings',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 6),
            Text(
              ar ? 'تخصيص تجربة استخدام DeskFlow' : 'Customize your DeskFlow experience',
              style: const TextStyle(color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 24),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.language, color: AppTheme.primary),
                        const SizedBox(width: 10),
                        Text(
                          ar ? 'لغة التطبيق' : 'Application language',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      ar
                          ? 'العربية هي اللغة الافتراضية. يمكنك التبديل إلى الإنجليزية في أي وقت.'
                          : 'Arabic is the default language. You can switch to English at any time.',
                      style: const TextStyle(color: AppTheme.textSecondary),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      key: ValueKey(appLocaleController.locale.languageCode),
                      initialValue: appLocaleController.locale.languageCode,
                      decoration: InputDecoration(
                        labelText: ar ? 'اللغة' : 'Language',
                        border: const OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'ar', child: Text('العربية')),
                        DropdownMenuItem(value: 'en', child: Text('English')),
                      ],
                      onChanged: (value) async {
                        if (value == null) return;
                        try {
                          await appLocaleController.setLanguage(value);
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(value == 'ar'
                                  ? 'تم تغيير اللغة إلى العربية'
                                  : 'Language changed to English'),
                            ),
                          );
                        } catch (error) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Could not save language preference: $error')),
                          );
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const Icon(Icons.auto_awesome, color: AppTheme.primary),
                title: Text(ar ? 'DeskFlow AI' : 'DeskFlow AI'),
                subtitle: Text(
                  ar
                      ? 'مساعد ذكي لتحليل المشروعات والمهام واقتراح الإجراءات.'
                      : 'An AI assistant for project insights, task analysis and action suggestions.',
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
