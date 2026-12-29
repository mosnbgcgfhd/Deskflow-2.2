import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/app_locale_controller.dart';
import '../../core/theme.dart';
import '../../services/deskflow_connectors_service.dart';

class ConnectorsScreen extends StatefulWidget {
  const ConnectorsScreen({super.key});
  @override
  State<ConnectorsScreen> createState() => _ConnectorsScreenState();
}

class _ConnectorsScreenState extends State<ConnectorsScreen> {
  final _service = DeskFlowConnectorsService();
  final _telegramChat = TextEditingController();
  bool _loading = true;
  bool _busy = false;
  List<Map<String, dynamic>> _connections = [];
  bool get _ar => appLocaleController.isArabic;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _telegramChat.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final rows = await _service.fetchStatus();
      if (mounted) setState(() => _connections = rows);
    } catch (e) {
      _message('${_ar ? "تعذر تحميل حالات الربط" : "Could not load connector status"}: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Map<String, dynamic>? _connection(String provider) {
    for (final row in _connections) {
      if (row['provider'] == provider && row['status'] != 'disconnected') {
        return row;
      }
    }
    return null;
  }

  Future<void> _connect(String provider) async {
    setState(() => _busy = true);
    try {
      final uri = await _service.startOAuth(provider);
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened) throw StateError('Could not open the authorization page.');
      if (mounted) _message(_ar
          ? 'أكمل التفويض في المتصفح ثم ارجع واضغط تحديث.'
          : 'Complete authorization in the browser, then return and refresh.');
    } catch (e) {
      _message('${_ar ? "تعذر بدء الربط" : "Could not start connection"}: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _disconnect(Map<String, dynamic> row) async {
    final id = row['id']?.toString();
    if (id == null) return;
    setState(() => _busy = true);
    try {
      await _service.disconnect(id);
      await _refresh();
    } catch (e) {
      _message('${_ar ? "تعذر فصل الربط" : "Could not disconnect"}: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _configureTelegram() async {
    final value = _telegramChat.text.trim();
    if (value.isEmpty) {
      _message(_ar ? 'أدخل Chat ID أولاً.' : 'Enter a Chat ID first.');
      return;
    }
    setState(() => _busy = true);
    try {
      await _service.configureTelegram(value);
      _telegramChat.clear();
      await _refresh();
      _message(_ar ? 'تم حفظ إعداد Telegram.' : 'Telegram configuration saved.');
    } catch (e) {
      _message('${_ar ? "تعذر إعداد Telegram" : "Could not configure Telegram"}: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _message(String value) {
    if (mounted) ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(value)));
  }

  @override
  Widget build(BuildContext context) {
    final items = [
      ('google_calendar', _ar ? 'Google Calendar' : 'Google Calendar',
        _ar ? 'قراءة وكتابة أحداث التقويم' : 'Read and write calendar events',
        Icons.calendar_month_outlined),
      ('google_drive', 'Google Drive',
        _ar ? 'الوصول للملفات التي يختارها التطبيق' : 'Access files created or opened by the app',
        Icons.cloud_outlined),
      ('github', 'GitHub',
        _ar ? 'المستودعات والمشكلات وطلبات الدمج حسب صلاحيات التطبيق' :
          'Repositories, issues and pull requests within app permissions',
        Icons.code),
    ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(children: [
          Expanded(child: Text(_ar ? 'الربط والتكاملات' : 'Connectors',
            style: Theme.of(context).textTheme.headlineSmall)),
          IconButton(onPressed: _busy ? null : _refresh,
            icon: const Icon(Icons.refresh)),
        ]),
        Text(_ar ? 'اتصالات شخصية بحساباتك الخارجية.' :
          'Personal connections to your external accounts.',
          style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 16),
        if (_loading) const Center(child: CircularProgressIndicator()),
        for (final item in items) _connectorCard(
          item.$1, item.$2, item.$3, item.$4),
        _telegramCard(),
      ],
    );
  }

  Widget _connectorCard(String provider, String title, String subtitle, IconData icon) {
    final row = _connection(provider);
    final connected = row != null && row['status'] == 'active';
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: AppTheme.primary.withValues(alpha: .10),
          child: Icon(icon, color: AppTheme.primary),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(connected
          ? '${_ar ? "متصل" : "Connected"} • ${row?['account_label'] ?? ''}'
          : subtitle),
        trailing: _busy ? const SizedBox(width: 20, height: 20,
          child: CircularProgressIndicator(strokeWidth: 2))
          : connected
            ? TextButton(
                onPressed: () => _disconnect(row!),
                child: Text(_ar ? 'فصل' : 'Disconnect'))
            : FilledButton(
                onPressed: () => _connect(provider),
                child: Text(_ar ? 'ربط' : 'Connect')),
      ),
    );
  }

  Widget _telegramCard() {
    final row = _connection('telegram');
    final connected = row != null && row['status'] == 'active';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const CircleAvatar(child: Icon(Icons.send_outlined)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Telegram', style: TextStyle(fontWeight: FontWeight.w700)),
              Text(connected
                ? '${_ar ? "متصل" : "Connected"} • ${row?['account_label'] ?? ''}'
                : (_ar ? 'إرسال الرسائل فقط' : 'Send messages only')),
            ])),
            if (connected)
              TextButton(onPressed: () => _disconnect(row!),
                child: Text(_ar ? 'فصل' : 'Disconnect')),
          ]),
          if (!connected) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _telegramChat,
              decoration: InputDecoration(
                labelText: _ar ? 'Telegram Chat ID' : 'Telegram Chat ID',
                hintText: 'e.g. 123456789',
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FilledButton(
                onPressed: _busy ? null : _configureTelegram,
                child: Text(_ar ? 'حفظ إعداد Telegram' : 'Save Telegram setup'),
              ),
            ),
          ],
        ]),
      ),
    );
  }
}
