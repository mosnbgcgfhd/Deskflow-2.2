import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../models/organization_role.dart';
import '../../models/profile.dart';
import '../../services/member_service.dart';
import '../../services/role_service.dart';
import 'role_management_screen.dart';

class TeamScreen extends StatefulWidget {
  final Set<String> permissions;
  const TeamScreen({super.key, this.permissions = const {}});
  @override
  State<TeamScreen> createState() => _TeamScreenState();
}

class _TeamScreenState extends State<TeamScreen> {
  final _memberService = MemberService();
  final _roleService = RoleService();
  final _client = Supabase.instance.client;
  List<Profile> _members = [];
  List<OrganizationRole> _roles = [];
  Map<String, String> _roleNames = {};
  RealtimeChannel? _presenceChannel;
  bool _loading = true;
  bool get _canInvite => widget.permissions.contains('team.invite');
  bool get _canManageMembers => widget.permissions.contains('team.manage_members');
  bool get _canManageRoles => widget.permissions.contains('team.manage_roles');

  @override
  void initState() { super.initState(); _load(); _subscribeToPresenceChanges(); }
  @override
  void dispose() { final ch = _presenceChannel; if (ch != null) _client.removeChannel(ch); super.dispose(); }

  Future<void> _load() async {
    try {
      final members = widget.permissions.contains('team.view') ? await _memberService.fetchOrgMembers() : <Profile>[];
      final needsRoles = _canManageRoles || _canInvite || _canManageMembers;
      final roles = needsRoles ? await _roleService.fetchRoles() : <OrganizationRole>[];
      final roleNames = widget.permissions.contains('team.view') ? await _roleService.fetchRoleNames() : <String, String>{};
      if (!mounted) return;
      setState(() { _members = members; _roles = roles; _roleNames = roleNames; _loading = false; });
    } catch (e) { if (mounted) { setState(() => _loading = false); ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not load team: $e'))); } }
  }

  void _subscribeToPresenceChanges() {
    _presenceChannel = _client.channel('team-presence')
      .onPostgresChanges(event: PostgresChangeEvent.update, schema: 'public', table: 'profiles', callback: (payload) {
        if (!mounted) return;
        final row = payload.newRecord; final id = row['id'] as String; final index = _members.indexWhere((m) => m.id == id);
        if (index < 0) return;
        setState(() { _members[index] = Profile.fromMap(row); });
      })
      .onPostgresChanges(event: PostgresChangeEvent.insert, schema: 'public', table: 'profiles', callback: (_) => _load())
      .subscribe();
  }

  String _legacyRole(OrganizationRole role) => role.slug == 'owner_admin' ? 'admin' : role.slug == 'workspace_manager' ? 'manager' : 'employee';

  Future<void> _inviteDialog() async {
    if (_roles.isEmpty) await _load();
    if (!mounted) return;
    final email = TextEditingController(); final name = TextEditingController();
    final available = _roles.where((r) => r.isActive && r.slug != 'owner_admin').toList();
    if (available.isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No assignable roles are available.'))); email.dispose(); name.dispose(); return; }
    String selectedRoleId = available.first.id; String? error; bool saving = false; bool sent = false;
    await showDialog<void>(context: context, builder: (dialogContext) => StatefulBuilder(builder: (context, setDialog) => AlertDialog(
      title: const Text('Invite team member'),
      content: SizedBox(width: 380, child: sent ? const Text('Invitation email sent successfully.') : Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Full name')),
        const SizedBox(height: 10), TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
        const SizedBox(height: 10), DropdownButtonFormField<String>(initialValue: selectedRoleId, decoration: const InputDecoration(labelText: 'Role'), items: available.map((r) => DropdownMenuItem(value: r.id, child: Text(r.name))).toList(), onChanged: (v) => setDialog(() => selectedRoleId = v ?? selectedRoleId)),
        if (error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(error!, style: const TextStyle(color: Colors.red))),
      ])),
      actions: sent ? [FilledButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Done'))] : [
        TextButton(onPressed: saving ? null : () => Navigator.pop(dialogContext), child: const Text('Cancel')),
        FilledButton(onPressed: saving ? null : () async {
          if (name.text.trim().isEmpty || email.text.trim().isEmpty) { setDialog(() => error = 'Name and email are required.'); return; }
          setDialog(() => saving = true);
          try {
            final role = available.firstWhere((r) => r.id == selectedRoleId);
            await _memberService.inviteEmployee(email: email.text, fullName: name.text, role: _legacyRole(role), roleId: role.id);
            setDialog(() { sent = true; saving = false; });
          } catch (e) { setDialog(() { error = e.toString(); saving = false; }); }
        }, child: Text(saving ? 'Sending…' : 'Send invitation')),
      ],
    )));
    email.dispose(); name.dispose(); await _load();
  }

  Future<void> _changeMemberRole(Profile member) async {
    final assignable = _roles.where((r) => r.isActive && r.slug != 'owner_admin').toList();
    if (assignable.isEmpty) return;
    String selected = member.roleId != null && assignable.any((r) => r.id == member.roleId) ? member.roleId! : assignable.first.id;
    final confirmed = await showDialog<String>(context: context, builder: (context) => StatefulBuilder(builder: (context, setDialog) => AlertDialog(
      title: Text('Change role for ${member.fullName}'),
      content: DropdownButtonFormField<String>(initialValue: selected, items: assignable.map((r) => DropdownMenuItem(value: r.id, child: Text(r.name))).toList(), onChanged: (v) => setDialog(() => selected = v ?? selected)),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(context, selected), child: const Text('Save'))],
    )));
    if (confirmed == null || confirmed == member.roleId) return;
    try {
      final role = assignable.firstWhere((r) => r.id == confirmed);
      await _client.from('profiles').update({'role_id': role.id, 'role': _legacyRole(role)}).eq('id', member.id);
      await _load();
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not change role: $e'))); }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    return Padding(padding: const EdgeInsets.all(24), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(width: double.infinity, child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 8, children: [const Text('Team', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        if (_canManageRoles) OutlinedButton.icon(onPressed: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => const RoleManagementScreen())); await _load(); }, icon: const Icon(Icons.admin_panel_settings_outlined), label: const Text('Manage roles')),
        if (_canInvite) ElevatedButton.icon(onPressed: _inviteDialog, icon: const Icon(Icons.person_add_alt, size: 18), label: const Text('Invite member')),
      ])),
      const SizedBox(height: 20),
      Expanded(child: _members.isEmpty ? const Center(child: Text('No team members yet.')) : ListView.separated(
        itemCount: _members.length, separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (context, i) { final m = _members[i]; final online = m.presence == 'online'; final roleName = m.roleId == null ? m.role.dbValue : (_roleNames[m.roleId] ?? m.role.dbValue);
          return ListTile(leading: CircleAvatar(child: Text(m.fullName.isNotEmpty ? m.fullName[0].toUpperCase() : '?')),
            title: Text(m.fullName), subtitle: Text(m.title?.isNotEmpty == true ? '${m.title} • $roleName' : roleName),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.circle, size: 10, color: online ? AppTheme.success : Colors.grey), const SizedBox(width: 6), Text(m.presence, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
              if (_canManageMembers && widget.permissions.contains('team.invite') && m.id != _client.auth.currentUser?.id) IconButton(tooltip: 'Change role', icon: const Icon(Icons.manage_accounts_outlined), onPressed: () => _changeMemberRole(m)),
            ]));
        },
      )),
    ]));
  }
}
