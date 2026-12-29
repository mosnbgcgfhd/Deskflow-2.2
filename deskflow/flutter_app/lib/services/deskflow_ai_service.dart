import 'package:supabase_flutter/supabase_flutter.dart';

class DeskFlowAiService {
  final SupabaseClient _client = Supabase.instance.client;

  Future<Map<String, dynamic>> sendMessage({
    required String message,
    String? conversationId,
    String contextType = 'general',
    String? contextId,
    String? model,
  }) async {
    final response = await _client.functions.invoke(
      'deskflow-ai',
      body: {
        'message': message,
        if (conversationId != null) 'conversation_id': conversationId,
        'context_type': contextType,
        if (model != null && model.trim().isNotEmpty) 'model': model.trim(),
        if (contextId != null) 'context_id': contextId,
      },
    );

    final data = response.data;
    if (response.status >= 400) {
      final message = data is Map
          ? (data['error']?.toString() ?? 'AI request failed.')
          : 'AI request failed (${response.status}).';
      throw StateError(message);
    }
    if (data is! Map) throw StateError('Invalid response from DeskFlow AI.');
    return Map<String, dynamic>.from(data);
  }

  Future<String?> fetchDefaultModel() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    final row = await _client
        .from('user_preferences')
        .select('default_ai_model')
        .eq('user_id', user.id)
        .maybeSingle();
    final value = row?['default_ai_model'];
    return value is String && value.trim().isNotEmpty ? value.trim() : null;
  }

  Future<List<Map<String, dynamic>>> fetchMessages(String conversationId) async {
    final rows = await _client
        .from('ai_messages')
        .select('id, role, content, metadata, created_at')
        .eq('conversation_id', conversationId)
        .order('created_at', ascending: true);

    return (rows as List)
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }

  Future<List<Map<String, dynamic>>> fetchConversations() async {
    final rows = await _client
        .from('ai_conversations')
        .select('id, title, context_type, created_at, updated_at')
        .order('updated_at', ascending: false)
        .limit(50);

    return (rows as List)
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }

  Future<void> deleteConversation(String conversationId) async {
    await _client
        .from('ai_conversations')
        .delete()
        .eq('id', conversationId);
  }
}
