import 'package:supabase_flutter/supabase_flutter.dart';

class OpenRouterModel {
  final String id;
  final String name;
  final String? provider;
  final String? contextLength;
  final String? promptPrice;
  final String? completionPrice;

  const OpenRouterModel({
    required this.id,
    required this.name,
    this.provider,
    this.contextLength,
    this.promptPrice,
    this.completionPrice,
  });

  factory OpenRouterModel.fromJson(Map<String, dynamic> json) {
    return OpenRouterModel(
      id: json['id'].toString(),
      name: (json['name'] ?? json['id']).toString(),
      provider: json['provider']?.toString(),
      contextLength: json['context_length']?.toString(),
      promptPrice: json['prompt_price']?.toString(),
      completionPrice: json['completion_price']?.toString(),
    );
  }
}

class OpenRouterModelService {
  final SupabaseClient _client = Supabase.instance.client;

  Future<List<OpenRouterModel>> fetchModels() async {
    final response = await _client.functions.invoke('openrouter-models');
    final data = response.data;
    if (response.status >= 400 || data is! Map || data['ok'] != true) {
      final message = data is Map
          ? (data['error']?.toString() ?? 'Could not load AI models')
          : 'Could not load AI models (${response.status})';
      throw StateError(message);
    }
    final rows = data['models'];
    if (rows is! List) return [];
    return rows.whereType<Map>()
        .map((row) => OpenRouterModel.fromJson(Map<String, dynamic>.from(row)))
        .toList();
  }
}
