import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/theme.dart';
import '../models/notification_item.dart';
import '../screens/notifications/notification_center_screen.dart';
import '../services/notification_service.dart';

class NotificationBell extends StatefulWidget {
  const NotificationBell({super.key});
  @override
  State<NotificationBell> createState() => _NotificationBellState();
}
class _NotificationBellState extends State<NotificationBell> {
  final _service = NotificationService();
  List<NotificationItem> _items = [];
  RealtimeChannel? _channel;

  @override
  void initState() {
    super.initState();
    _load();
    _channel = _service.subscribeToMine((item) {
      if (mounted) setState(() => _items = [item, ..._items]);
    });
  }

  Future<void> _load() async {
    try {
      final rows = await _service.fetchMine();
      if (mounted) setState(() => _items = rows);
    } catch (e) { debugPrint('Notification badge load failed: $e'); }
  }

  @override
  void dispose() { _channel?.unsubscribe(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final count = _items.where((n) => !n.read).length;
    return IconButton(
      tooltip: 'Notifications',
      onPressed: () async {
        await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => const NotificationCenterScreen()));
        _load();
      },
      icon: Stack(clipBehavior: Clip.none, children: [
        const Icon(Icons.notifications_outlined),
        if (count > 0) Positioned(right: -5, top: -5,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
            decoration: const BoxDecoration(color: AppTheme.danger, shape: BoxShape.circle),
            child: Text(count > 99 ? '99+' : '$count',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700)),
          )),
      ]),
    );
  }
}
