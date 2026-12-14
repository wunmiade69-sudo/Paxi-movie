import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/paxi_theme.dart';

class AdminAssistantPage extends StatefulWidget {
  const AdminAssistantPage({required this.client, super.key});

  final SupabaseClient client;

  @override
  State<AdminAssistantPage> createState() => _AdminAssistantPageState();
}

class _AdminAssistantPageState extends State<AdminAssistantPage> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final List<_AssistantMessage> _messages = [
    const _AssistantMessage(
      fromAssistant: true,
      text: 'Hello. I’m PAXI’s admin assistant. Ask me about content rights, '
          'publishing checks, catalogue availability, downloads, previews, '
          'or the admin workflow.',
    ),
  ];
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _send([String? suggestedPrompt]) async {
    if (_sending) return;
    final message = (suggestedPrompt ?? _controller.text).trim();
    if (message.isEmpty) return;

    _controller.clear();
    setState(() {
      _messages.add(_AssistantMessage(text: message, fromAssistant: false));
      _sending = true;
    });
    _scrollToLatest();

    try {
      final previousMessages = _messages
          .take(_messages.length - 1)
          .toList(growable: false);
      final history = previousMessages
          .skip(previousMessages.length > 10 ? previousMessages.length - 10 : 0)
          .map(
            (item) => <String, String>{
              'role': item.fromAssistant ? 'assistant' : 'user',
              'text': item.text,
            },
          )
          .toList(growable: false);

      final response = await widget.client.functions.invoke(
        'admin-ai-assistant',
        body: {
          'message': message,
          'history': history,
        },
      );
      final payload = response.data;
      if (payload is Map && payload['error'] is String) {
        throw StateError(payload['error'] as String);
      }
      final result = payload is Map ? payload['data'] : null;
      final answer = result is Map ? result['answer'] : null;
      if (answer is! String || answer.trim().isEmpty) {
        throw StateError('PAXI AI returned an empty response. Please try again.');
      }
      if (!mounted) return;
      setState(() {
        _messages.add(
          _AssistantMessage(
            fromAssistant: true,
            text: answer.trim(),
          ),
        );
      });
    } catch (error) {
      if (!mounted) return;
      final message = error
          .toString()
          .replaceFirst(RegExp(r'^(StateError|Exception):\s*'), '');
      setState(() {
        _messages.add(
          _AssistantMessage(
            fromAssistant: true,
            text: 'I could not complete that request. $message',
            isError: true,
          ),
        );
      });
    } finally {
      if (mounted) {
        setState(() => _sending = false);
        _scrollToLatest();
      }
    }
  }

  void _scrollToLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('PAXI Admin AI'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Icon(
              Icons.auto_awesome_rounded,
              color: PaxiColors.goldOnDark,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: PaxiColors.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: PaxiColors.gold.withValues(alpha: 0.22)),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.verified_user_outlined, color: PaxiColors.goldOnDark),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Admin-only and read-only. The assistant can explain PAXI data and workflows, but it cannot approve licences, publish titles, or change account records. Human review remains required.',
                    style: TextStyle(
                      color: PaxiColors.textSecondary,
                      fontSize: 11,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
              itemCount: _messages.length + (_sending ? 1 : 0),
              itemBuilder: (context, index) {
                if (_sending && index == _messages.length) {
                  return const _AssistantTypingIndicator();
                }
                return _MessageBubble(message: _messages[index]);
              },
            ),
          ),
          if (_messages.length == 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _PromptChip(
                    label: 'Which licences need attention?',
                    onTap: () => _send('Which licence statuses should I review first?'),
                  ),
                  _PromptChip(
                    label: 'Why is a Trakt title not playable?',
                    onTap: () => _send('Explain why a Trakt discovery title may not have preview or download options.'),
                  ),
                  _PromptChip(
                    label: 'Publishing checklist',
                    onTap: () => _send('Give me a checklist before publishing a movie on PAXI.'),
                  ),
                ],
              ),
            ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
              decoration: BoxDecoration(
                color: PaxiColors.card,
                border: Border(
                  top: BorderSide(color: PaxiColors.textTertiary.withValues(alpha: 0.18)),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      minLines: 1,
                      maxLines: 5,
                      maxLength: 2000,
                      textCapitalization: TextCapitalization.sentences,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'Ask the PAXI admin assistant…',
                        border: OutlineInputBorder(),
                        counterText: '',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 48,
                    height: 48,
                    child: IconButton.filled(
                      constraints: const BoxConstraints.tightFor(width: 48, height: 48),
                      padding: EdgeInsets.zero,
                      tooltip: 'Send message',
                      onPressed: _sending ? null : () => _send(),
                      icon: _sending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.send_rounded),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AssistantMessage {
  const _AssistantMessage({
    required this.text,
    required this.fromAssistant,
    this.isError = false,
  });

  final String text;
  final bool fromAssistant;
  final bool isError;
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final _AssistantMessage message;

  @override
  Widget build(BuildContext context) {
    final isAssistant = message.fromAssistant;
    return Align(
      alignment: isAssistant ? Alignment.centerLeft : Alignment.centerRight,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: message.isError
                ? PaxiColors.error.withValues(alpha: 0.10)
                : isAssistant
                    ? PaxiColors.card
                    : PaxiColors.cardAlt,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: message.isError
                  ? PaxiColors.error.withValues(alpha: 0.35)
                  : PaxiColors.textTertiary.withValues(alpha: 0.15),
            ),
          ),
          child: SelectableText(
            message.text,
            style: TextStyle(
              color: message.isError ? PaxiColors.error : PaxiColors.textPrimary,
              fontSize: 13,
              height: 1.5,
            ),
          ),
        ),
      ),
    );
  }
}

class _AssistantTypingIndicator extends StatelessWidget {
  const _AssistantTypingIndicator();

  @override
  Widget build(BuildContext context) {
    return const Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 9),
            Text(
              'PAXI AI is reviewing the request…',
              style: TextStyle(color: PaxiColors.textSecondary, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

class _PromptChip extends StatelessWidget {
  const _PromptChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      label: Text(label),
      onPressed: onTap,
      side: BorderSide(color: PaxiColors.gold.withValues(alpha: 0.24)),
    );
  }
}
