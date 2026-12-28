import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/app_locale_controller.dart';
import '../../core/theme.dart';
import '../../models/notification_item.dart';
import '../../services/notification_service.dart';

class NotificationCenterScreen extends StatefulWidget {
  const NotificationCenterScreen({super.key});
  @override
  State<NotificationCenterScreen> createState() => _NotificationCenterScreenState();
}
class _NotificationCenterScreenState extends State<NotificationCenterScreen> {
  final _service = NotificationService();
  List<NotificationItem> _items = [];
  bool _unreadOnly = false, _loading = true;
  RealtimeChannel? _channel;
  bool get _ar => appLocaleController.isArabic;

  @override
  void initState() {
    super.initState();
    _load();
    _channel = _service.subscribeToMine((item) {
      if (!mounted) return;
      setState(() {
        _items.removeWhere((old) => old.id == item.id);
        _items.insert(0, item);
      });
    });
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final rows = await _service.fetchMine(unreadOnly: _unreadOnly);
      if (mounted) setState(() => _items = rows);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${_ar ? "تعذر تحميل الإشعارات" : "Could not load notifications"}: $e')));
    } finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _markRead(NotificationItem item) async {
    if (item.read) return;
    await _service.markRead(item.id);
    if (mounted) setState(() {
      final index = _items.indexWhere((e) => e.id == item.id);
      if (index >= 0) {
        final old = _items[index];
        _items[index] = NotificationItem(id: old.id, title: old.title, body: old.body,
          read: true, createdAt: old.createdAt);
      }
    });
  }

  Future<void> _markAll() async {
    await _service.markAllRead();
    await _load();
  }

  @override
  void dispose() { _channel?.unsubscribe(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final unread = _items.where((e) => !e.read).length;
    return Scaffold(
      appBar: AppBar(
        title: Text(_ar ? 'مركز الإشعارات' : 'Notification centre'),
        actions: [
          TextButton.icon(
            onPressed: unread == 0 ? null : _markAll,
            icon: const Icon(Icons.done_all),
            label: Text(_ar ? 'قراءة الكل' : 'Mark all read'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(children: [
            Expanded(child: Text(_ar ? '$unread إشعار غير مقروء' : '$unread unread notifications',
              style: Theme.of(context).textTheme.bodySmall)),
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(value: false, label: Text(_ar ? 'الكل' : 'All')),
                ButtonSegment(value: true, label: Text(_ar ? 'غير مقروء' : 'Unread')),
              ],
              selected: {_unreadOnly},
              onSelectionChanged: (v) { setState(() => _unreadOnly = v.first); _load(); },
            ),
          ])),
        const Divider(height: 1),
        Expanded(child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
            ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.notifications_none, size: 48, color: AppTheme.textSecondary.withValues(alpha: .6)),
                const SizedBox(height: 12),
                Text(_ar ? 'لا توجد إشعارات هنا' : 'You are all caught up'),
                const SizedBox(height: 6),
                Text(_ar ? 'ستظهر التحديثات الجديدة في هذا المكان.' : 'New updates will appear here.',
                  style: Theme.of(context).textTheme.bodySmall),
              ]))
            : RefreshIndicator(onRefresh: _load, child: ListView.separated(
                padding: const EdgeInsets.all(16), itemCount: _items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final item = _items[index];
                  return Card(child: ListTile(
                    onTap: () => _markRead(item),
                    leading: CircleAvatar(
                      backgroundColor: item.read ? Theme.of(context).colorScheme.surfaceContainerHighest
                          : AppTheme.primary.withValues(alpha: .12),
                      child: Icon(item.read ? Icons.notifications_none : Icons.notifications_active_outlined,
                        color: item.read ? AppTheme.textSecondary : AppTheme.primary),
                    ),
                    title: Text(item.title, style: TextStyle(fontWeight: item.read ? FontWeight.w500 : FontWeight.w800)),
                    subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (item.body?.isNotEmpty == true) Text(item.body!),
                      const SizedBox(height: 4),
                      Text(MaterialLocalizations.of(context).formatShortDate(item.createdAt.toLocal()),
                        style: Theme.of(context).textTheme.bodySmall),
                    ]),
                    trailing: item.read ? null : Container(width: 9, height: 9,
                      decoration: const BoxDecoration(color: AppTheme.primary, shape: BoxShape.circle)),
                  ));
                },
              )),
        ),
      ]),
    );
  }
}
