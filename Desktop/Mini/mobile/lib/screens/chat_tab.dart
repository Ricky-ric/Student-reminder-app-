// Language: Dart (Flutter)
// Purpose: Tab 2 UI providing a conversational interface with Gemini 2.5 Flash.
//          Triggers automatic assignment refresh & alarm sync when sync_required is true.

/*import 'package:flutter/material.dart';
import '../services/api_service.dart';

class _ChatMessage {
  final String text;
  final bool isUser;
  final List<String> toolsCalled;

  _ChatMessage({
    required this.text,
    required this.isUser,
    this.toolsCalled = const [],
  });
}

class ChatTab extends StatefulWidget {
  final ApiService apiService;
  final Future<void> Function() onDatabaseMutated;

  const ChatTab({
    super.key,
    required this.apiService,
    required this.onDatabaseMutated,
  });

  @override
  State<ChatTab> createState() => _ChatTabState();
}

class _ChatTabState extends State<ChatTab> {
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<_ChatMessage> _messages = [
    _ChatMessage(
      text:
          'Hi! Tell me about an upcoming CAT or assignment (e.g., "Remind me CSC 412 Lab 2 is due Friday at 5 PM"), or ask me to break down a study topic.',
      isUser: false,
    ),
  ];

  bool _isSending = false;

  Future<void> _sendMessage() async {
    final text = _inputController.text.trim();
    if (text.isEmpty || _isSending) return;

    setState(() {
      _messages.add(_ChatMessage(text: text, isUser: true));
      _isSending = true;
      _inputController.clear();
    });
    _scrollToBottom();

    try {
      final chatReply = await widget.apiService.sendChatMessage(text);

      // If Gemini executed add_assignment or mark_assignment_completed,
      // immediately refresh Tab 1 and reschedule Android local notifications.
      if (chatReply.syncRequired) {
        await widget.onDatabaseMutated();
      }

      if (!mounted) return;
      setState(() {
        _messages.add(
          _ChatMessage(
            text: chatReply.reply,
            isUser: false,
            toolsCalled: chatReply.toolsCalled,
          ),
        );
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _messages.add(
          _ChatMessage(
            text: 'Could not reach the Study Assistant: $e',
            isUser: false,
          ),
        );
      });
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
        _scrollToBottom();
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            controller: _scrollController,
            padding: const EdgeInsets.all(12),
            itemCount: _messages.length,
            itemBuilder: (context, index) {
              final msg = _messages[index];
              return Align(
                alignment:
                    msg.isUser ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.8,
                  ),
                  decoration: BoxDecoration(
                    color: msg.isUser
                        ? Theme.of(context).colorScheme.primaryContainer
                        : Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(msg.text),
                      // Show a subtle badge when Gemini triggered a database action
                      if (msg.toolsCalled.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          children: msg.toolsCalled
                              .map(
                                (tool) => Chip(
                                  label: Text(
                                    'Synced: $tool',
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                  visualDensity: VisualDensity.compact,
                                ),
                              )
                              .toList(),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        if (_isSending)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: LinearProgressIndicator(),
          ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _inputController,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _sendMessage(),
                    decoration: const InputDecoration(
                      hintText: 'Ask AI or add a deadline...',
                      border: OutlineInputBorder(),
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _isSending ? null : _sendMessage,
                  icon: const Icon(Icons.send),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}*/