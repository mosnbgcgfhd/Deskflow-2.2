import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AppThemeController extends ChangeNotifier {
  ThemeMode _mode = ThemeMode.system;
  bool _loaded = false;

  ThemeMode get mode => _mode;
  bool get isLoaded => _loaded;
  String get preference => switch (_mode) {
    ThemeMode.light => 'light',
    ThemeMode.dark => 'dark',
    _ => 'system',
  };

  Future<void> load() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user != null) {
      try {
        final row = await Supabase.instance.client
            .from('user_preferences')
            .select('theme')
            .eq('user_id', user.id)
            .maybeSingle();
        _apply(row?['theme']?.toString() ?? 'system');
      } catch (_) {
        _apply('system');
      }
    } else {
      _apply('system');
    }
    _loaded = true;
  }

  Future<void> setTheme(String value) async {
    if (!['system', 'light', 'dark'].contains(value)) return;
    final previous = _mode;
    _apply(value);
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    try {
      final client = Supabase.instance.client;
      final profile = await client.from('profiles')
          .select('organization_id').eq('id', user.id).single();
      await client.from('user_preferences').upsert({
        'user_id': user.id,
        'organization_id': profile['organization_id'],
        'theme': value,
      }, onConflict: 'user_id');
    } catch (_) {
      _mode = previous;
      notifyListeners();
      rethrow;
    }
  }

  void _apply(String value) {
    _mode = switch (value) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    notifyListeners();
  }
}

final appThemeController = AppThemeController();
