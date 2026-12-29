import 'package:flutter/material.dart';
import '../services/openrouter_model_service.dart';

class AiModelPicker extends StatefulWidget {
  final String? value;
  final ValueChanged<String> onChanged;
  final bool compact;
  const AiModelPicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.compact = false,
  });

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
        return const SizedBox(
          width: 22, height: 22,
          child: CircularProgressIndicator(strokeWidth: 2),
        );
      }
      if (snapshot.hasError || !snapshot.hasData || snapshot.data!.isEmpty) {
        return IconButton(
          tooltip: 'تعذر تحميل الموديلات',
          onPressed: () => setState(() => _future = _service.fetchModels()),
          icon: const Icon(Icons.refresh),
        );
      }
      final models = snapshot.data!;
      final selected = models.any((m) => m.id == widget.value)
          ? widget.value : models.first.id;
      return DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: selected,
          isExpanded: !widget.compact,
          hint: const Text('AI model'),
          items: [
            for (final model in models)
              DropdownMenuItem(
                value: model.id,
                child: Text(
                  model.name,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ),
          ],
          onChanged: (value) {
            if (value != null) widget.onChanged(value);
          },
        ),
      );
    },
  );
}
