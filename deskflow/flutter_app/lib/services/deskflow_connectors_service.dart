import 'package:supabase_flutter/supabase_flutter.dart';

class DeskFlowConnectorsService {
  final SupabaseClient _client = Supabase.instance.client;

  Future<Map<String, dynamic>> _invoke(String action, {Map<String, dynamic> body = const {}}) async {
    final response = await _client.functions.invoke(
      'deskflow-connectors',
      method: HttpMethod.post,
      queryParameters: {'action': action},
      body: body,
    );
    final data = response.data;
    if (response.status >= 400 || data is! Map || data['ok'] != true) {
      throw StateError(data is Map
        ? (data['error']?.toString() ?? 'Connector request failed')
        : 'Connector request failed (${response.status})');
    }
    return Map<String, dynamic>.from(data);
  }

  Future<List<Map<String, dynamic>>> status() async {
    final data = await _invoke('status');
    final rows = data['connections'];
    return rows is List
      ? rows.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : [];
  }

  Future<Uri> start(String provider) async {
    final data = await _invoke('start', body: {'provider': provider});
    final uri = Uri.tryParse(data['authorization_url']?.toString() ?? '');
    if (uri == null || uri.scheme != 'https') throw StateError('Invalid OAuth URL');
    return uri;
  }

  Future<List<Map<String, dynamic>>> githubInstallations() async {
    final data = await _invoke('github-installations');
    final rows = data['installations'];
    return rows is List
      ? rows.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : [];
  }

  Future<void> selectGithubInstallation(int id) async {
    await _invoke('github-select-installation', body: {'installation_id': id});
  }

  Future<void> configureTelegram(String chatId) async {
    await _invoke('telegram-configure', body: {'chat_id': chatId.trim()});
  }

  Future<Map<String, dynamic>> approveAiAction(String actionId) async {
    final response = await _client.functions.invoke(
      'deskflow-ai',
      method: HttpMethod.post,
      body: {'action': 'approve_connector_action', 'action_id': actionId},
    );
    final data = response.data;
    if (response.status >= 400 || data is! Map || data['ok'] != true) {
      throw StateError(data is Map
          ? (data['error']?.toString() ?? 'Connector action failed')
          : 'Connector action failed (${response.status})');
    }
    return Map<String, dynamic>.from(data);
  }

  Future<void> disconnect(String id) async {
    await _invoke('disconnect', body: {'connection_id': id});
  }
}
