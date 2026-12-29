import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../services/deskflow_connectors_service.dart';

class ConnectorsScreen extends StatefulWidget {
  const ConnectorsScreen({super.key});
  @override
  State<ConnectorsScreen> createState() => _ConnectorsScreenState();
}

class _ConnectorsScreenState extends State<ConnectorsScreen> with WidgetsBindingObserver {
  final _service = DeskFlowConnectorsService();
  final _telegramChat = TextEditingController();
  bool _loading = true, _busy = false, _refreshing = false;
  List<Map<String, dynamic>> _connections = [], _installations = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _telegramChat.dispose();
    super.dispose();
  }

  Map<String, dynamic>? _active(String provider) {
    for (final c in _connections) {
      if (c['provider'] == provider && c['status'] == 'active') return c;
    }
    return null;
  }

  Future<void> _refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      final rows = await _service.status();
      if (!mounted) return;
      setState(() => _connections = rows);
      if (_active('github') != null) {
        try { _installations = await _service.githubInstallations(); } catch (_) {}
      }
    } catch (e) { _toast('$e'); }
    finally {
      _refreshing = false;
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _connect(String provider) async {
    setState(() => _busy = true);
    try {
      final uri = await _service.start(provider);
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw StateError('Could not open OAuth page');
      }
    } catch (e) { _toast('$e'); }
    finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _disconnect(Map<String, dynamic> row) async {
    setState(() => _busy = true);
    try { await _service.disconnect(row['id'].toString()); await _refresh(); }
    catch (e) { _toast('$e'); }
    finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _selectInstallation(int id) async {
    setState(() => _busy = true);
    try { await _service.selectGithubInstallation(id); await _refresh(); }
    catch (e) { _toast('$e'); }
    finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _saveTelegram() async {
    if (_telegramChat.text.trim().isEmpty) { _toast('Enter Telegram Chat ID'); return; }
    setState(() => _busy = true);
    try {
      await _service.configureTelegram(_telegramChat.text.trim());
      _telegramChat.clear();
      await _refresh();
    } catch (e) { _toast('$e'); }
    finally { if (mounted) setState(() => _busy = false); }
  }

  void _toast(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  @override
  Widget build(BuildContext context) {
    final entries = <(String, String, IconData)>[
      ('google_calendar', 'Google Calendar', Icons.calendar_month_outlined),
      ('google_drive', 'Google Drive', Icons.cloud_outlined),
      ('github', 'GitHub', Icons.code),
    ];
    final github = _active('github');
    final selectedInstall = github?['settings'] is Map
      ? (github!['settings']['github_installation_id'] as num?)?.toInt() : null;

    return ListView(padding: const EdgeInsets.all(16), children: [
      Row(children: [
        Expanded(child: Text('Connectors', style: Theme.of(context).textTheme.headlineSmall)),
        IconButton(onPressed: _busy ? null : _refresh, icon: const Icon(Icons.refresh)),
      ]),
      const Text('Personal account connections. OAuth credentials remain on the server.'),
      if (_loading) const LinearProgressIndicator(),
      for (final item in entries) _providerTile(item.$1, item.$2, item.$3),
      if (github != null) ...[
        const SizedBox(height: 8),
        Text('GitHub App installation', style: Theme.of(context).textTheme.titleMedium),
        if (_installations.isEmpty)
          const Text('No available installations. Install the DeskFlow GitHub App and refresh.')
        else DropdownButtonFormField<int>(
          value: _installations.any((e) => e['id'] == selectedInstall) ? selectedInstall : null,
          decoration: const InputDecoration(labelText: 'Select installation'),
          items: _installations.map((e) => DropdownMenuItem<int>(
            value: (e['id'] as num).toInt(),
            child: Text('${e['account'] ?? 'GitHub'} (${e['repository_selection'] ?? 'repositories'})'),
          )).toList(),
          onChanged: _busy ? null : (v) { if (v != null) _selectInstallation(v); },
        ),
      ],
      const SizedBox(height: 16),
      Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          const ListTile(leading: Icon(Icons.send_outlined), title: Text('Telegram'),
            subtitle: Text('Send-only integration')),
          if (_active('telegram') == null) ...[
            TextField(controller: _telegramChat, decoration: const InputDecoration(labelText: 'Telegram Chat ID')),
            const SizedBox(height: 8),
            Align(alignment: AlignmentDirectional.centerEnd,
              child: FilledButton(onPressed: _busy ? null : _saveTelegram, child: const Text('Save Telegram'))),
          ] else
            TextButton(onPressed: _busy ? null : () => _disconnect(_active('telegram')!),
              child: const Text('Disconnect')),
        ],
      ))),
    ]);
  }

  Widget _providerTile(String provider, String title, IconData icon) {
    final row = _active(provider);
    return Card(margin: const EdgeInsets.only(top: 10), child: ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(row == null ? 'Not connected' : 'Connected • ${row['account_label'] ?? ''}'),
      trailing: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
        : row == null ? FilledButton(onPressed: () => _connect(provider), child: const Text('Connect'))
        : TextButton(onPressed: () => _disconnect(row), child: const Text('Disconnect')),
    ));
  }
}
