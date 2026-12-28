import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/notification_item.dart';

class NotificationService {
  final SupabaseClient _client = Supabase.instance.client;

  Future<List<NotificationItem>> fetchMine({bool unreadOnly = false}) async {
    final userId = _client.auth.currentUser!.id;
    var query = _client.from('notifications').select().eq('recipient_id', userId);
    if (unreadOnly) query = query.eq('read', false);
    final rows = await query.order('created_at', ascending: false).limit(100);
    return (rows as List).map((r) => NotificationItem.fromMap(r)).toList();
  }

  Future<void> markRead(String id) async {
    await _client.from('notifications').update({'read': true})
        .eq('id', id).eq('recipient_id', _client.auth.currentUser!.id);
  }

  Future<void> markAllRead() async {
    await _client.from('notifications').update({'read': true})
        .eq('recipient_id', _client.auth.currentUser!.id).eq('read', false);
  }

  /// Categories are controlled by the recipient's personal notification settings.
  /// Existing callers default to task_updates; new callers should pass the exact category.
  Future<void> send({
    required String organizationId,
    required String recipientId,
    required String title,
    String? body,
    String category = 'task_updates',
  }) async {
    const supported = {'task_updates', 'project_updates', 'team_updates', 'ai_updates'};
    final safeCategory = supported.contains(category) ? category : 'task_updates';
    try {
      final pref = await _client.from('user_preferences')
          .select('notification_preferences')
          .eq('user_id', recipientId)
          .maybeSingle();
      final raw = pref?['notification_preferences'];
      if (raw is Map && raw[safeCategory] == false) return;
    } catch (error) {
      // Preference lookup is best-effort; do not silently drop a notification on read failure.
      // The insert below remains protected by notifications RLS.
      // ignore: avoid_print
      print('DeskFlow notification preference lookup failed: $error');
    }
    await _client.from('notifications').insert({
      'organization_id': organizationId,
      'recipient_id': recipientId,
      'title': title,
      'body': body,
      'category': safeCategory,
    });
  }

  RealtimeChannel subscribeToMine(void Function(NotificationItem item) onInsert) {
    final userId = _client.auth.currentUser!.id;
    return _client.channel('notifications:user:$userId')
      .onPostgresChanges(
        event: PostgresChangeEvent.insert, schema: 'public', table: 'notifications',
        filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq,
          column: 'recipient_id', value: userId),
        callback: (payload) => onInsert(NotificationItem.fromMap(payload.newRecord)),
      ).subscribe();
  }
}
