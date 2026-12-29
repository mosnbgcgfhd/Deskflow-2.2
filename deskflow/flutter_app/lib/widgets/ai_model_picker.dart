import 'package:flutter/material.dart';
import '../services/openrouter_model_service.dart';

class AiModelPicker extends StatefulWidget {
  final String? value;
  final ValueChanged<String> onChanged;
  final String? label;
  const AiModelPicker({super.key, required this.value, required this.onChanged, this.label});

  @override
  State<AiModelPicker> createState() => _AiModelPickerState();
}

class _AiModelPickerState extends State<AiModelPicker> {
  final _service = OpenRouterModelService();
  late Future<List<OpenRouterModel>> _future;

  @override
  void initState() {
    super.initState();
    _future = _service.fetchModels();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<OpenRouterModel>>(
    future: _future,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const SizedBox(width: 22, height: 22,
          child: CircularProgressIndicator(strokeWidth: 2));
      }
      if (snapshot.hasError || !snapshot.hasData || snapshot.data!.isEmpty) {
        return TextButton.icon(
          onPressed: () => setState(() => _future = _service.fetchModels()),
          icon: const Icon(Icons.refresh),
          label: Text(widget.label ?? 'Reload models'),
        );
      }
      final models = snapshot.data!;
      final selected = models.any((m) => m.id == widget.value) ? widget.value : null;
      return DropdownButtonFormField<String>(
        value: selected,
        isExpanded: true,
        decoration: InputDecoration(labelText: widget.label ?? 'AI model'),
        items: models.map((m) => DropdownMenuItem(
          value: m.id,
          child: Text(m.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        )).toList(),
        onChanged: (v) { if (v != null) widget.onChanged(v); },
      );
    },
  );
}
