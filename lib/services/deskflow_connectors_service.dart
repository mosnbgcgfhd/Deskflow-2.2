import 'package:supabase_flutter/supabase_flutter.dart';

class DeskFlowConnectorsService {
  final SupabaseClient _client = Supabase.instance.client;

  Future<Map<String, dynamic>> _invoke(String action,
      {Map<String, dynamic> body = const {}}) async {
    final response = await _client.functions.invoke(
      'deskflow-connectors',
      method: HttpMethod.post,
      queryParameters: {'action': action},
      body: body,
    );
    final data = response.data;
    if (response.status >= 400 || data is! Map || data['ok'] != true) {
      final message = data is Map
          ? (data['error']?.toString() ?? 'Connector request failed')
          : 'Connector request failed (${response.status})';
      throw StateError(message);
    }
    return Map<String, dynamic>.from(data);
  }

  Future<List<Map<String, dynamic>>> fetchStatus() async {
    final data = await _invoke('status');
    final rows = data['connections'];
    if (rows is! List) return [];
    return rows.whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<Uri> startOAuth(String provider) async {
    final data = await _invoke('start', body: {'provider': provider});
    final raw = data['authorization_url']?.toString();
    final uri = raw == null ? null : Uri.tryParse(raw);
    if (uri == null || !uri.hasScheme || !['https'].contains(uri.scheme)) {
      throw StateError('The connector returned an invalid authorization URL.');
    }
    return uri;
  }

  Future<void> configureTelegram(String chatId) async {
    await _invoke('telegram-configure', body: {'chat_id': chatId.trim()});
  }

  Future<void> disconnect(String connectionId) async {
    await _invoke('disconnect', body: {'connection_id': connectionId});
  }
}
