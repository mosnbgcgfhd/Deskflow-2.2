import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// User-scoped locale preference. Arabic is the safe default for new users.
class AppLocaleController extends ChangeNotifier {
  Locale _locale = const Locale('ar');
  bool _loaded = false;

  Locale get locale => _locale;
  bool get isArabic => _locale.languageCode == 'ar';
  bool get isLoaded => _loaded;

  final SupabaseClient _client = Supabase.instance.client;

  Future<void> load() async {
    final user = _client.auth.currentUser;
    if (user == null) {
      _apply('ar');
      _loaded = true;
      return;
    }

    try {
      final row = await _client
          .from('user_preferences')
          .select('language')
          .eq('user_id', user.id)
          .maybeSingle();

      if (row != null) {
        _apply(row['language'] == 'en' ? 'en' : 'ar');
      } else {
        final profile = await _client
            .from('profiles')
            .select('organization_id')
            .eq('id', user.id)
            .maybeSingle();

        if (profile != null) {
          await _client.from('user_preferences').upsert({
            'user_id': user.id,
            'organization_id': profile['organization_id'],
            'language': 'ar',
            'theme': 'system',
          }, onConflict: 'user_id');
        }
        _apply('ar');
      }
    } catch (error) {
      debugPrint('Could not load DeskFlow language preference: $error');
      _apply('ar');
    } finally {
      _loaded = true;
    }
  }

  Future<void> setLanguage(String languageCode) async {
    if (languageCode != 'ar' && languageCode != 'en') return;

    final previous = _locale.languageCode;
    _apply(languageCode);

    final user = _client.auth.currentUser;
    if (user == null) return;

    try {
      final profile = await _client
          .from('profiles')
          .select('organization_id')
          .eq('id', user.id)
          .single();

      await _client.from('user_preferences').upsert({
        'user_id': user.id,
        'organization_id': profile['organization_id'],
        'language': languageCode,
        'theme': 'system',
      }, onConflict: 'user_id');
    } catch (error) {
      _apply(previous);
      rethrow;
    }
  }

  void _apply(String code) {
    final next = Locale(code);
    if (_locale.languageCode == next.languageCode) return;
    _locale = next;
    notifyListeners();
  }
}

final appLocaleController = AppLocaleController();
