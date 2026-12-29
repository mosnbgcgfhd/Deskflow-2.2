import 'package:flutter/material.dart';
import '../../models/organization_role.dart';
import '../../services/role_service.dart';

class RoleManagementScreen extends StatefulWidget {
  const RoleManagementScreen({super.key});
  @override
  State<RoleManagementScreen> createState() => _RoleManagementScreenState();
}

class _RoleManagementScreenState extends State<RoleManagementScreen> {
  final _service = RoleService();
  List<OrganizationRole> _roles = [];
  List<PermissionDefinition> _catalog = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final values = await Future.wait([_service.fetchRoles(includeInactive: true), _service.fetchPermissionCatalog()]);
      if (!mounted) return;
      setState(() { _roles = values[0] as List<OrganizationRole>; _catalog = values[1] as List<PermissionDefinition>; _loading = false; _error = null; });
    } catch (e) { if (mounted) setState(() { _loading = false; _error = e.toString(); }); }
  }

  Future<void> _editRole([OrganizationRole? role]) async {
    final name = TextEditingController(text: role?.name ?? '');
    final description = TextEditingController(text: role?.description ?? '');
    final selected = <String>{...?role?.permissions};
    String? error;
    bool saving = false;
    await showDialog<void>(context: context, builder: (dialogContext) => StatefulBuilder(builder: (context, setDialog) {
      final grouped = <String, List<PermissionDefinition>>{};
      for (final permission in _catalog.where((p) => p.key != 'org.settings.manage')) {
        (grouped[permission.module] ??= []).add(permission);
      }
      return AlertDialog(
        title: Text(role == null ? 'Create custom role' : 'Edit ${role.name}'),
        content: SizedBox(width: 520, height: 520, child: Column(children: [
          TextField(controller: name, maxLength: 60, decoration: const InputDecoration(labelText: 'Role name')),
          TextField(controller: description, maxLines: 2, decoration: const InputDecoration(labelText: 'Description')),
          const SizedBox(height: 8),
          const Align(alignment: Alignment.centerLeft, child: Text('Permissions', style: TextStyle(fontWeight: FontWeight.bold))),
          const SizedBox(height: 4),
          Expanded(child: ListView(children: grouped.entries.map((entry) => ExpansionTile(
            initiallyExpanded: true,
            title: Text(entry.key.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w700)),
            children: entry.value.map((p) => CheckboxListTile(
              dense: true, value: selected.contains(p.key), title: Text(p.label), subtitle: Text(p.description),
              onChanged: (v) => setDialog(() { if (v == true) { selected.add(p.key); } else { selected.remove(p.key); } }),
            )).toList(),
          )).toList())),
          if (error != null) Align(alignment: Alignment.centerLeft, child: Text(error!, style: const TextStyle(color: Colors.red))),
        ])),
        actions: [
          TextButton(onPressed: saving ? null : () => Navigator.pop(dialogContext), child: const Text('Cancel')),
          FilledButton(onPressed: saving ? null : () async {
            setDialog(() => saving = true);
            try {
              if (role == null) {
                await _service.createCustomRole(name: name.text, description: description.text, permissions: selected);
              } else {
                await _service.updateCustomRole(role: role, name: name.text, description: description.text, permissions: selected);
              }
              if (dialogContext.mounted) Navigator.pop(dialogContext);
            } catch (e) { setDialog(() { saving = false; error = e.toString(); }); }
          }, child: Text(saving ? 'Saving…' : 'Save role')),
        ],
      );
    }));
    name.dispose(); description.dispose();
    if (mounted) _load();
  }

  Future<void> _deactivate(OrganizationRole role) async {
    final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Deactivate role?'),
      content: Text('“${role.name}” will no longer be available for new assignments. All members currently using this role must be reassigned before it can be deactivated.'),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Deactivate'))],
    ));
    if (confirmed != true) return;
    try { await _service.deactivateCustomRole(role); await _load(); }
    catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not deactivate role: $e'))); }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return Scaffold(
      appBar: AppBar(title: const Text('Roles & permissions')),
      floatingActionButton: FloatingActionButton.extended(onPressed: () => _editRole(), icon: const Icon(Icons.add), label: const Text('Create role')),
      body: _error != null ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Text(_error!), ElevatedButton(onPressed: _load, child: const Text('Retry'))]))
        : ListView(padding: const EdgeInsets.all(16), children: [
          const Card(child: Padding(padding: EdgeInsets.all(14), child: Text('Built-in roles are protected. Create custom roles and select exactly which actions members can perform. Organization-owner settings permission is reserved for the Owner / Admin role.'))),
          for (final role in _roles) Card(child: ListTile(
            leading: Icon(role.isSystem ? Icons.verified_user_outlined : Icons.admin_panel_settings_outlined),
            title: Text(role.name), subtitle: Text('${role.description ?? ''}\n${role.permissions.length} permissions${role.isActive ? '' : ' • Inactive'}'), isThreeLine: true,
            trailing: role.isSystem ? const Icon(Icons.lock_outline) : PopupMenuButton<String>(itemBuilder: (_) => const [PopupMenuItem(value: 'edit', child: Text('Edit')), PopupMenuItem(value: 'deactivate', child: Text('Deactivate'))], onSelected: (v) => v == 'edit' ? _editRole(role) : _deactivate(role)),
          )),
          const SizedBox(height: 80),
        ]),
    );
  }
}
