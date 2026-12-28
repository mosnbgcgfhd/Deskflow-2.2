import 'package:flutter/material.dart';
import '../../core/app_locale_controller.dart';
import '../../core/theme.dart';
import '../../services/deskflow_ai_service.dart';

class AiConversationHistorySheet extends StatefulWidget {
  final String? selectedId;
  final ValueChanged<String> onOpen;
  const AiConversationHistorySheet({super.key, this.selectedId, required this.onOpen});
  @override
  State<AiConversationHistorySheet> createState() => _AiConversationHistorySheetState();
}
class _AiConversationHistorySheetState extends State<AiConversationHistorySheet> {
  final _service = DeskFlowAiService();
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  bool get _ar => appLocaleController.isArabic;

  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try {
      final items = await _service.fetchConversations();
      if (mounted) setState(() => _items = items);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${_ar ? "تعذر تحميل المحادثات" : "Could not load chats"}: $e')));
    } finally { if (mounted) setState(() => _loading = false); }
  }
  Future<void> _delete(String id) async {
    final yes = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: Text(_ar ? 'حذف المحادثة؟' : 'Delete conversation?'),
      content: Text(_ar ? 'سيتم حذف المحادثة ورسائلها نهائياً.' : 'This permanently deletes the conversation and its messages.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(_ar ? 'إلغاء' : 'Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(_ar ? 'حذف' : 'Delete')),
      ]));
    if (yes != true) return;
    await _service.deleteConversation(id);
    if (mounted) setState(() => _items.removeWhere((e) => e['id'] == id));
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width > 600;
    return SafeArea(child: Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
      child: SizedBox(width: wide ? 520 : double.infinity, height: MediaQuery.sizeOf(context).height * .72,
        child: Column(children: [
          Row(children: [
            const Icon(Icons.history, color: AppTheme.primary),
            const SizedBox(width: 10),
            Expanded(child: Text(_ar ? 'سجل المحادثات' : 'Chat history',
              style: Theme.of(context).textTheme.titleLarge)),
            IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
          ]),
          const Divider(),
          Expanded(child: _loading ? const Center(child: CircularProgressIndicator())
            : _items.isEmpty ? Center(child: Text(_ar ? 'لا توجد محادثات سابقة' : 'No previous conversations'))
            : ListView.separated(itemCount: _items.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final item = _items[i];
                final id = item['id'].toString();
                return ListTile(
                  selected: id == widget.selectedId,
                  leading: const CircleAvatar(child: Icon(Icons.chat_bubble_outline)),
                  title: Text(item['title']?.toString().isNotEmpty == true
                    ? item['title'].toString() : (_ar ? 'محادثة جديدة' : 'New conversation'),
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(item['updated_at']?.toString() ?? item['created_at']?.toString() ?? '',
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                  onTap: () { Navigator.pop(context); widget.onOpen(id); },
                  trailing: IconButton(tooltip: _ar ? 'حذف' : 'Delete',
                    onPressed: () => _delete(id), icon: const Icon(Icons.delete_outline)),
                );
              })),
        ]),
      ),
    ));
  }
}
