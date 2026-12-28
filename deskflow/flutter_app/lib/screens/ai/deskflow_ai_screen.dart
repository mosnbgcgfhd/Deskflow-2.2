import 'package:flutter/material.dart';
import '../../core/app_locale_controller.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../models/profile.dart';
import '../../services/auth_service.dart';
import '../../services/deskflow_ai_service.dart';
import '../../services/task_service.dart';

class DeskFlowAiScreen extends StatefulWidget {
  final String contextType;
  final String? contextId;

  const DeskFlowAiScreen({
    super.key,
    this.contextType = 'general',
    this.contextId,
  });

  @override
  State<DeskFlowAiScreen> createState() => _DeskFlowAiScreenState();
}

class _DeskFlowAiScreenState extends State<DeskFlowAiScreen> {
  final _service = DeskFlowAiService();
  final _taskService = TaskService();
  final _controller = TextEditingController();
  final _scrollController = ScrollController();

  final List<Map<String, dynamic>> _messages = [];
  Profile? _profile;
  String? _conversationId;
  bool _sending = false;

  bool get _ar => appLocaleController.isArabic;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final profile = await AuthService().fetchMyProfile();
      if (mounted) setState(() => _profile = profile);
    } catch (_) {}
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;

    _controller.clear();
    setState(() {
      _sending = true;
      _messages.add({'role': 'user', 'content': text, 'actions': []});
    });
    _scrollToBottom();

    try {
      final result = await _service.sendMessage(
        message: text,
        conversationId: _conversationId,
        contextType: widget.contextType,
        contextId: widget.contextId,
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
      _scrollToBottom();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _messages.add({
          'role': 'assistant',
          'content': _ar
              ? 'تعذر إكمال الطلب: $error'
              : 'I could not complete that request: $error',
          'actions': <dynamic>[],
        });
        _sending = false;
      });
      _scrollToBottom();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _newConversation() async {
    setState(() {
      _conversationId = null;
      _messages.clear();
    });
  }

  Future<void> _approveActions(List<dynamic> rawActions) async {
    final profile = _profile;
    if (profile == null || !profile.role.canManageProjects) return;

    final actions = rawActions
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    if (actions.isEmpty) return;

    final approved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_ar ? 'مراجعة المهام المقترحة' : 'Review suggested tasks'),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: actions.map((action) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.task_alt, color: AppTheme.primary),
                    title: Text(action['title']?.toString() ?? ''),
                    subtitle: Text(
                      '${action['priority'] ?? 'medium'}'
                      '${action['due_date'] == null ? '' : ' • ${action['due_date']}'}',
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(_ar ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(_ar ? 'إنشاء المهام' : 'Create tasks'),
          ),
        ],
      ),
    );

    if (approved != true || !mounted) return;

    var created = 0;
    for (final action in actions) {
      try {
        final due = DateTime.tryParse(action['due_date']?.toString() ?? '');
        await _taskService.createTask(
          organizationId: profile.organizationId,
          projectId: action['project_id'].toString(),
          title: action['title'].toString(),
          description: action['description']?.toString(),
          priority: ['low', 'medium', 'high'].contains(action['priority'])
              ? action['priority'].toString()
              : 'medium',
          dueDate: due,
        );
        created++;
      } catch (error) {
        debugPrint('DeskFlow AI task suggestion was not created: $error');
      }
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_ar
            ? 'تم إنشاء $created من ${actions.length} مهمة'
            : 'Created $created of ${actions.length} tasks'),
      ),
    );
  }

  Widget _messageBubble(Map<String, dynamic> message) {
    final isUser = message['role'] == 'user';
    final actions = message['actions'] is List
        ? List<dynamic>.from(message['actions'])
        : <dynamic>[];

    return Align(
      alignment: isUser ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Card(
          color: isUser ? AppTheme.primary.withValues(alpha: 0.08) : null,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  message['content']?.toString() ?? '',
                  style: const TextStyle(height: 1.55),
                ),
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.primary.withValues(alpha: 0.15)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _ar ? 'إجراءات مقترحة' : 'Suggested actions',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        ...actions.whereType<Map>().map((action) => Padding(
                          padding: const EdgeInsets.only(bottom: 5),
                          child: Text('• ${action['title'] ?? ''}'),
                        )),
                        const SizedBox(height: 8),
                        if (_profile?.role.canManageProjects == true)
                          FilledButton.icon(
                            onPressed: () => _approveActions(actions),
                            icon: const Icon(Icons.check, size: 18),
                            label: Text(_ar ? 'مراجعة وموافقة' : 'Review & approve'),
                          )
                        else
                          Text(
                            _ar
                                ? 'تحتاج صلاحية مدير أو مسؤول لتنفيذ هذه الإجراءات.'
                                : 'Manager or admin permission is required to apply these actions.',
                            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              const CircleAvatar(
                backgroundColor: Color(0xFFE9EAFE),
                child: Icon(Icons.auto_awesome, color: AppTheme.primary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('DeskFlow AI', style: Theme.of(context).textTheme.titleMedium),
                    Text(
                      _ar ? 'مساعد مساحة العمل' : 'Your workspace assistant',
                      style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: _ar ? 'محادثة جديدة' : 'New conversation',
                onPressed: _newConversation,
                icon: const Icon(Icons.add_comment_outlined),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: _messages.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.auto_awesome, size: 42, color: AppTheme.primary),
                        const SizedBox(height: 14),
                        Text(
                          _ar ? 'كيف أقدر أساعدك في شغلك؟' : 'How can I help with your work?',
                          style: Theme.of(context).textTheme.titleLarge,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _ar
                              ? 'اسأل عن المشروعات والمهام أو اطلب تحليلًا لأداء الفريق.'
                              : 'Ask about projects and tasks, or request a team performance analysis.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppTheme.textSecondary),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(16),
                  itemCount: _messages.length + (_sending ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (_sending && index == _messages.length) {
                      return Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                ),
                                const SizedBox(width: 10),
                                Text(_ar ? 'جاري التفكير...' : 'Thinking...'),
                              ],
                            ),
                          ),
                        ),
                      );
                    }
                    return _messageBubble(_messages[index]);
                  },
                ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    decoration: InputDecoration(
                      hintText: _ar ? 'اكتب سؤالك هنا...' : 'Ask DeskFlow AI...',
                      filled: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _sending ? null : _send,
                  icon: const Icon(Icons.send),
                  tooltip: _ar ? 'إرسال' : 'Send',
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
