import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
      final row = await _client.from('user_preferences')
          .select('language').eq('user_id', user.id).maybeSingle();
      _apply(row?['language'] == 'en' ? 'en' : 'ar');
      if (row == null) {
        final profile = await _client.from('profiles')
            .select('organization_id').eq('id', user.id).maybeSingle();
        if (profile != null) {
          await _client.from('user_preferences').upsert({
            'user_id': user.id,
            'organization_id': profile['organization_id'],
            'language': 'ar',
          }, onConflict: 'user_id');
        }
      }
    } catch (error) {
      debugPrint('Could not load DeskFlow language preference: $error');
      _apply('ar');
    } finally {
      _loaded = true;
    }
  }

  Future<void> setLanguage(String code) async {
    if (code != 'ar' && code != 'en') return;
    final old = _locale.languageCode;
    _apply(code);
    final user = _client.auth.currentUser;
    if (user == null) return;
    try {
      final profile = await _client.from('profiles')
          .select('organization_id').eq('id', user.id).single();
      await _client.from('user_preferences').upsert({
        'user_id': user.id,
        'organization_id': profile['organization_id'],
        'language': code,
      }, onConflict: 'user_id');
    } catch (error) {
      _apply(old);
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
