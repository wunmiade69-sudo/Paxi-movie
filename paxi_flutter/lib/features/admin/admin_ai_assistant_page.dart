import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/paxi_theme.dart';
import '../../core/widgets/paxi_components.dart';

class AdminAiAssistantPage extends StatefulWidget {
  const AdminAiAssistantPage({required this.client, super.key});

  final SupabaseClient client;

  @override
  State<AdminAiAssistantPage> createState() => _AdminAiAssistantPageState();
}

class _AdminAiAssistantPageState extends State<AdminAiAssistantPage> {
  final _composerController = TextEditingController();
  final _messages = <_AdminChatMessage>[];
  bool _sending = false;
  String? _error;

  static const _suggestions = [
    'Summarise the checks required before approving a content licence.',
    'Why might preview or download access be blocked?',
    'What should I check when a title is missing from the catalogue?',
  ];

  @override
  void dispose() {
    _composerController.dispose();
    super.dispose();
  }

  Future<void> _send([String? suggestedPrompt]) async {
    final message = (suggestedPrompt ?? _composerController.text).trim();
    if (_sending || message.isEmpty) {
      return;
    }
    if (message.length > 2000) {
      setState(() => _error = 'Keep each message to 2,000 characters or fewer.');
      return;
    }

    final previousMessages = _messages.length > 10
        ? _messages.sublist(_messages.length - 10)
        : List<_AdminChatMessage>.from(_messages);
    setState(() {
      _composerController.clear();
      _messages.add(_AdminChatMessage(role: 'user', text: message));
      _sending = true;
      _error = null;
    });

    try {
      final response = await widget.client.functions.invoke(
        'admin-ai-assistant',
        body: {
          'message': message,
          'history': previousMessages
              .map((item) => {'role': item.role, 'text': item.text})
              .toList(growable: false),
        },
      );

      final payload = response.data;
      if (payload is! Map) {
        throw Exception('PAXI AI returned an unexpected response.');
      }
      final serverError = payload['error'];
      if (serverError is String && serverError.trim().isNotEmpty) {
        throw Exception(serverError);
      }

      final data = payload['data'];
      final answer = data is Map ? data['answer'] : null;
      if (answer is! String || answer.trim().isEmpty) {
        throw Exception('PAXI AI could not produce an answer. Please try again.');
      }

      final rawSummary = data is Map ? data['contextSummary'] : null;
      final summary = rawSummary is Map
          ? Map<String, dynamic>.from(rawSummary)
          : null;
      if (mounted) {
        setState(() {
          _messages.add(
            _AdminChatMessage(
              role: 'assistant',
              text: answer.trim(),
              contextSummary: summary,
            ),
          );
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString().replaceFirst('Exception: ', '');
        });
      }
    } finally {
      if (mounted) {
        setState(() => _sending = false);
      }
    }
  }

  Widget _buildWelcome() {
    return PaxiSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.auto_awesome_rounded,
                color: PaxiColors.goldOnDark,
                size: 24,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Your PAXI operations assistant',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Ask about catalogue operations, distribution rights, territory checks, previews, downloads and common support issues. Answers use an aggregate snapshot of PAXI data.',
            style: TextStyle(
              color: PaxiColors.textSecondary,
              height: 1.45,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 14),
          for (final prompt in _suggestions)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: ActionChip(
                  avatar: const Icon(Icons.arrow_outward_rounded, size: 15),
                  label: Text(prompt),
                  onPressed: _sending ? null : () => _send(prompt),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMessage(_AdminChatMessage message) {
    final isUser = message.role == 'user';
    final colors = Theme.of(context).colorScheme;
    final summary = message.contextSummary;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.88,
        ),
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isUser ? colors.primaryContainer : colors.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isUser ? colors.primary.withValues(alpha: 0.2) : colors.outlineVariant,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isUser ? Icons.person_outline_rounded : Icons.auto_awesome_rounded,
                    size: 15,
                    color: isUser ? colors.onPrimaryContainer : PaxiColors.goldOnDark,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    isUser ? 'You' : 'PAXI AI',
                    style: TextStyle(
                      color: isUser ? colors.onPrimaryContainer : colors.onSurface,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SelectableText(
                message.text,
                style: TextStyle(
                  color: isUser ? colors.onPrimaryContainer : colors.onSurface,
                  height: 1.45,
                  fontSize: 13,
                ),
              ),
              if (summary != null) ...[
                const SizedBox(height: 10),
                Text(
                  'PAXI context loaded · ${summary['publishedMovieCount'] ?? 0} published titles · ${summary['totalRightsRecords'] ?? 0} rights records · ${summary['recentRightsSampleSize'] ?? 0} recent records sampled',
                  style: const TextStyle(
                    color: PaxiColors.textTertiary,
                    fontSize: 10,
                    height: 1.4,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildComposer() {
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _composerController,
                minLines: 1,
                maxLines: 4,
                maxLength: 2000,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'Ask PAXI AI…',
                  counterText: '',
                  border: OutlineInputBorder(),
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
                onSubmitted: (_) => _send(),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 48,
              width: 48,
              child: FilledButton(
                onPressed: _sending ? null : _send,
                style: FilledButton.styleFrom(
                  padding: EdgeInsets.zero,
                  backgroundColor: colors.primary,
                ),
                child: _sending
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
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('PAXI AI Assistant'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Center(
              child: Chip(
                avatar: const Icon(Icons.lock_outline_rounded, size: 14),
                label: const Text('Admin only'),
                visualDensity: VisualDensity.compact,
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
            child: PaxiSurface(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.verified_user_outlined,
                    color: PaxiColors.goldOnDark,
                    size: 19,
                  ),
                  const SizedBox(width: 9),
                  const Expanded(
                    child: Text(
                      'Read-only assistant. It cannot approve licences, publish titles, change user roles or initiate payments. Keep final rights decisions with a human reviewer.',
                      style: TextStyle(
                        color: PaxiColors.textSecondary,
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: _messages.isEmpty
                ? ListView(
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 16),
                    children: [_buildWelcome()],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                    itemCount: _messages.length + (_sending ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == _messages.length) {
                        return const Align(
                          alignment: Alignment.centerLeft,
                          child: Padding(
                            padding: EdgeInsets.only(bottom: 12, left: 8),
                            child: SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                        );
                      }
                      return _buildMessage(_messages[index]);
                    },
                  ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
              child: Material(
                color: Theme.of(context).colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        color: Theme.of(context).colorScheme.onErrorContainer,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onErrorContainer,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Dismiss error',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => setState(() => _error = null),
                        icon: const Icon(Icons.close_rounded, size: 17),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          _buildComposer(),
        ],
      ),
    );
  }
}

class _AdminChatMessage {
  const _AdminChatMessage({
    required this.role,
    required this.text,
    this.contextSummary,
  });

  final String role;
  final String text;
  final Map<String, dynamic>? contextSummary;
}
