import 'package:flutter/material.dart';
import '../../core/app_locale_controller.dart';
import '../../core/theme.dart';
import '../../models/profile.dart';
import '../../services/auth_service.dart';
import '../../services/deskflow_ai_service.dart';
import '../../services/deskflow_connectors_service.dart';
import '../../services/task_service.dart';
import '../../services/permission_service.dart';
import '../../widgets/ai_model_picker.dart';
import 'ai_conversation_history_sheet.dart';

class DeskFlowAiScreen extends StatefulWidget {
  final String contextType;
  final String? contextId;
  const DeskFlowAiScreen({super.key, this.contextType = 'general', this.contextId});
  @override
  State<DeskFlowAiScreen> createState() => _DeskFlowAiScreenState();
}

class _DeskFlowAiScreenState extends State<DeskFlowAiScreen> {
  final _service = DeskFlowAiService();
  final _connectorsService = DeskFlowConnectorsService();
  final _taskService = TaskService();
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  final List<Map<String, dynamic>> _messages = [];
  Profile? _profile;
  Set<String> _permissions = {};
  String? _conversationId;
  String? _selectedModel;
  bool _sending = false;
  bool get _ar => appLocaleController.isArabic;

  @override
  void initState() {
    super.initState();
    _loadProfile();
    _loadDefaultModel();
  }

  Future<void> _loadDefaultModel() async {
    try {
      final model = await _service.fetchDefaultModel();
      if (mounted) setState(() => _selectedModel = model);
    } catch (error) {
      debugPrint('Default AI model load failed: $error');
    }
  }

  Future<void> _loadProfile() async {
    try {
      final value = await AuthService().fetchMyProfile();
      final permissions = await PermissionService().fetchMyPermissions(roleId: value.roleId);
      if (mounted) setState(() { _profile = value; _permissions = permissions; });
    } catch (_) {}
  }

  Future<void> _send() async {
    final prompt = _controller.text.trim();
    if (prompt.isEmpty || _sending) return;
    _controller.clear();
    setState(() {
      _sending = true;
      _messages.add({'role': 'user', 'content': prompt, 'actions': <dynamic>[]});
    });
    _scrollBottom();
    try {
      final result = await _service.sendMessage(
        message: prompt,
        conversationId: _conversationId,
        contextType: widget.contextType,
        contextId: widget.contextId,
        model: _selectedModel,
      );
      if (!mounted) return;
      setState(() {
        _conversationId = result['conversation_id']?.toString();
        _messages.add({
          'role': 'assistant',
          'content': result['answer']?.toString() ?? '',
          'actions': result['actions'] is List ? result['actions'] : <dynamic>[],
        });
        _sending = false;
      });
      _scrollBottom();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _messages.add({
          'role': 'assistant',
          'content': _ar ? 'تعذر إكمال الطلب: $error' : 'Request failed: $error',
          'actions': <dynamic>[],
        });
        _sending = false;
      });
      _scrollBottom();
    }
  }

  Future<void> _openConversation(String id) async {
    setState(() { _sending = true; _messages.clear(); _conversationId = id; });
    try {
      final rows = await _service.fetchMessages(id);
      if (!mounted) return;
      setState(() {
        _messages.addAll(rows.map((row) {
          final metadata = row['metadata'];
          final actions = metadata is Map ? metadata['actions'] : null;
          return {
            'role': row['role'],
            'content': row['content'],
            'actions': actions is List ? actions : <dynamic>[],
          };
        }));
        _sending = false;
      });
      _scrollBottom();
    } catch (error) {
      if (mounted) {
        setState(() => _sending = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${_ar ? "تعذر فتح المحادثة" : "Could not open chat"}: $error')),
        );
      }
    }
  }

  Future<void> _showHistory() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => AiConversationHistorySheet(
      selectedId: _conversationId,
      onOpen: _openConversation,
    ),
  );

  void _newConversation() {
    if (_sending) return;
    setState(() { _conversationId = null; _messages.clear(); });
  }

  void _scrollBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _approveActions(List<dynamic> raw) async {
    final profile = _profile;
    if (profile == null || !_permissions.contains('ai.execute_actions') || !_permissions.contains('tasks.create')) return;
    final actions = raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    if (actions.isEmpty) return;
    final approved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_ar ? 'مراجعة المهام المقترحة' : 'Review suggested tasks'),
        content: SizedBox(width: 440, child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: actions.map((a) => ListTile(
            leading: const Icon(Icons.task_alt, color: AppTheme.primary),
            title: Text(a['title']?.toString() ?? ''),
            subtitle: Text('${a['priority'] ?? 'medium'}${a['due_date'] == null ? '' : ' • ${a['due_date']}'}'),
          )).toList()),
        )),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(_ar ? 'إلغاء' : 'Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(_ar ? 'إنشاء المهام' : 'Create tasks')),
        ],
      ),
    );
    if (approved != true || !mounted) return;
    var created = 0;
    for (final action in actions) {
      try {
        await _taskService.createTask(
          organizationId: profile.organizationId,
          projectId: action['project_id'].toString(),
          title: action['title'].toString(),
          description: action['description']?.toString(),
          priority: ['low', 'medium', 'high'].contains(action['priority']) ? action['priority'].toString() : 'medium',
          dueDate: DateTime.tryParse(action['due_date']?.toString() ?? ''),
        );
        created++;
      } catch (error) { debugPrint('AI suggested task failed: $error'); }
    }
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(_ar ? 'تم إنشاء $created من ${actions.length} مهمة' : 'Created $created of ${actions.length} tasks')));
  }

  bool _canApproveConnector(Map<String, dynamic> action) {
    final type = action['type']?.toString() ?? '';
    final permission = switch (type) {
      'telegram_send' => 'integrations.telegram.send',
      'google_calendar_list_events' => 'integrations.google_calendar.read',
      'google_calendar_create_event' || 'google_calendar_update_event' || 'google_calendar_delete_event' => 'integrations.google_calendar.write',
      'google_drive_list_files' => 'integrations.google_drive.read',
      'google_drive_create_file' || 'google_drive_update_file' || 'google_drive_delete_file' => 'integrations.google_drive.write',
      'github_request' => (action['payload'] is Map && (action['payload']['method']?.toString().toUpperCase() ?? 'GET') == 'GET')
          ? 'integrations.github.read' : 'integrations.github.write',
      _ => '',
    };
    return permission.isNotEmpty && _permissions.contains('ai.use') && _permissions.contains(permission);
  }

  Future<void> _approveConnectorAction(Map<String, dynamic> action) async {
    final id = action['id']?.toString();
    if (id == null || id.isEmpty || !_canApproveConnector(action)) return;
    final approved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_ar ? 'تأكيد تنفيذ الإجراء' : 'Confirm connector action'),
        content: Text(action['summary']?.toString() ?? action['type']?.toString() ?? ''),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(_ar ? 'إلغاء' : 'Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(_ar ? 'موافقة وتنفيذ' : 'Approve & run')),
        ],
      ),
    );
    if (approved != true || !mounted) return;
    setState(() => action['status'] = 'executing');
    try {
      final result = await _connectorsService.approveAiAction(id);
      if (!mounted) return;
      setState(() {
        action['status'] = result['status']?.toString() ?? 'succeeded';
        action['result'] = result['result'] ?? result;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_ar ? 'تم تنفيذ الإجراء بنجاح' : 'Connector action completed successfully')));
    } catch (error) {
      if (!mounted) return;
      setState(() { action['status'] = 'failed'; action['error'] = error.toString(); });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('${_ar ? 'فشل تنفيذ الإجراء' : 'Connector action failed'}: $error')));
    }
  }

  Widget _connectorActionTile(Map<String, dynamic> action) {
    final status = action['status']?.toString() ?? 'pending';
    final canApprove = _canApproveConnector(action);
    final details = action['summary']?.toString() ?? '${action['provider'] ?? ''} • ${action['type'] ?? ''}';
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(status == 'succeeded' ? Icons.check_circle : status == 'failed' ? Icons.error_outline : Icons.hub_outlined),
        title: Text(details),
        subtitle: Text(status == 'pending' ? (_ar ? 'بانتظار موافقتك' : 'Waiting for your approval') : status),
        trailing: status == 'pending' && canApprove
            ? FilledButton.tonal(onPressed: () => _approveConnectorAction(action), child: Text(_ar ? 'موافقة' : 'Approve'))
            : status == 'pending' ? Text(_ar ? 'لا توجد صلاحية' : 'No permission') : null,
      ),
    );
  }

  Widget _bubble(Map<String, dynamic> message) {
    final user = message['role'] == 'user';
    final actions = message['actions'] is List ? List<dynamic>.from(message['actions']) : <dynamic>[];
    return Align(
      alignment: user ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Card(
          color: user ? AppTheme.primary.withValues(alpha: .08) : null,
          child: Padding(padding: const EdgeInsets.all(14), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
              SelectableText(message['content']?.toString() ?? '',
                style: const TextStyle(height: 1.55)),
              if (actions.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(width: double.infinity, padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha: .06),
                    borderRadius: BorderRadius.circular(12)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_ar ? 'إجراءات مقترحة' : 'Suggested actions',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    ...actions.whereType<Map>().map((rawAction) {
                      final action = rawAction.cast<String, dynamic>();
                      final type = action['type']?.toString() ?? '';
                      if (type.isNotEmpty && type != 'task_create') return _connectorActionTile(action);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Text('• ${action['title'] ?? ''}'));
                    }),
                    if (actions.any((a) => a is Map && ((a['type']?.toString() ?? '').isEmpty || a['type'] == 'task_create')) &&
                        _permissions.contains('ai.execute_actions') && _permissions.contains('tasks.create')) ...[
                      const SizedBox(height: 8),
                      FilledButton.icon(
                        onPressed: () => _approveActions(actions.where((a) => a is Map && ((a['type']?.toString() ?? '').isEmpty || a['type'] == 'task_create')).toList()),
                        icon: const Icon(Icons.check, size: 18),
                        label: Text(_ar ? 'مراجعة وموافقة المهام' : 'Review & approve tasks')),
                    ]
                  ]),
                ),
              ],
            ],
          )),
        ),
      ),
    );
  }

  @override
  void dispose() { _controller.dispose(); _scroll.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Column(children: [
    Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 8), child: Row(children: [
      const CircleAvatar(backgroundColor: Color(0xFFE9EAFE),
        child: Icon(Icons.auto_awesome, color: AppTheme.primary)),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('DeskFlow AI', style: Theme.of(context).textTheme.titleMedium),
        Text(_ar ? 'مساعد مساحة العمل' : 'Your workspace assistant',
          style: Theme.of(context).textTheme.bodySmall),
      ])),
      IconButton(tooltip: _ar ? 'سجل المحادثات' : 'Chat history',
        onPressed: _showHistory, icon: const Icon(Icons.history)),
      IconButton(tooltip: _ar ? 'محادثة جديدة' : 'New conversation',
        onPressed: _newConversation, icon: const Icon(Icons.add_comment_outlined)),
    ])),
    const Divider(height: 1),
    Expanded(child: _messages.isEmpty
      ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(
          mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.auto_awesome, size: 44, color: AppTheme.primary),
            const SizedBox(height: 14),
            Text(_ar ? 'كيف أقدر أساعدك في شغلك؟' : 'How can I help with your work?',
              style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(_ar ? 'اسأل عن المشروعات والمهام أو اطلب تحليل أداء الفريق.'
              : 'Ask about projects and tasks, or request a team performance analysis.',
              textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
          ])))
      : ListView.builder(controller: _scroll, padding: const EdgeInsets.all(16),
          itemCount: _messages.length + (_sending ? 1 : 0),
          itemBuilder: (_, i) {
            if (_sending && i == _messages.length) {
              return Align(alignment: AlignmentDirectional.centerStart,
                child: Card(child: Padding(padding: const EdgeInsets.all(14),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const SizedBox(width: 16, height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2)),
                    const SizedBox(width: 10),
                    Text(_ar ? 'جاري التفكير...' : 'Thinking...'),
                  ]))));
            }
            return _bubble(_messages[i]);
          })),
    SafeArea(top: false, child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Align(alignment: AlignmentDirectional.centerStart,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: AiModelPicker(
              value: _selectedModel,
              label: _ar ? 'نموذج الذكاء الاصطناعي' : 'AI model',
              onChanged: (value) => setState(() => _selectedModel = value),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(child: TextField(controller: _controller, minLines: 1, maxLines: 4,
            textInputAction: TextInputAction.send, onSubmitted: (_) => _send(),
            decoration: InputDecoration(
              hintText: _ar ? 'اكتب سؤالك هنا...' : 'Ask DeskFlow AI...', filled: true))),
          const SizedBox(width: 8),
          IconButton.filled(onPressed: _sending ? null : _send,
            tooltip: _ar ? 'إرسال' : 'Send', icon: const Icon(Icons.send)),
        ]),
      ]),
    )),
  ]);
}
