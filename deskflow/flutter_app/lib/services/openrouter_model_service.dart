import 'package:supabase_flutter/supabase_flutter.dart';

class OpenRouterModel {
  final String id;
  final String name;
  final int? contextLength;
  final String? promptPrice;
  final String? completionPrice;

  const OpenRouterModel({
    required this.id,
    required this.name,
    this.contextLength,
    this.promptPrice,
    this.completionPrice,
  });

  factory OpenRouterModel.fromJson(Map<String, dynamic> json) => OpenRouterModel(
    id: json['id'].toString(),
    name: (json['name'] ?? json['id']).toString(),
    contextLength: json['context_length'] is int ? json['context_length'] as int : null,
    promptPrice: json['prompt_price']?.toString(),
    completionPrice: json['completion_price']?.toString(),
  );
}

class OpenRouterModelService {
  final SupabaseClient _client = Supabase.instance.client;

  Future<List<OpenRouterModel>> fetchModels() async {
    final response = await _client.functions.invoke('openrouter-models');
    final data = response.data;
    if (response.status >= 400 || data is! Map || data['ok'] != true) {
      throw StateError(data is Map
        ? (data['error']?.toString() ?? 'Could not load models')
        : 'Could not load models (${response.status})');
    }
    final rows = data['models'];
    if (rows is! List) return [];
    return rows.whereType<Map>()
      .map((e) => OpenRouterModel.fromJson(Map<String, dynamic>.from(e)))
      .toList();
  }
}
