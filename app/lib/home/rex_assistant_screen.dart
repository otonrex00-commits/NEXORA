import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'nexora_keyboard.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class RexAssistantScreen extends StatefulWidget {
  const RexAssistantScreen({super.key});

  @override
  State<RexAssistantScreen> createState() => _RexAssistantScreenState();
}

class _RexAssistantScreenState extends State<RexAssistantScreen> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  final List<_RexMessage> _messages = [
    const _RexMessage(
      text: 'Hi, I’m Rex. What can I do for you?',
      fromRex: true,
    ),
  ];
  bool _sending = false;
  bool _showNexoraKeyboard = false;
  bool get _useNexoraKeyboard => defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() {
      _messages.add(_RexMessage(text: text, fromRex: false));
      _controller.clear();
      _sending = true;
    });
    _jumpToBottom();
    try {
      final session = Supabase.instance.client.auth.currentSession;
      if (session == null) throw Exception('Sign in again to use Rex.');
      final response = await http.post(
        Uri.parse('https://nexora-rex-ai.nexora-connect-world.workers.dev'),
        headers: {
          'Authorization': 'Bearer ${session.accessToken}',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'messages': _messages.map((item) => {
            'role': item.fromRex ? 'assistant' : 'user',
            'content': item.text,
          }).toList(),
        }),
      );
      final data = jsonDecode(response.body);
      final answer = data is Map ? data['reply']?.toString() : null;
      if (response.statusCode < 200 || response.statusCode >= 300 ||
          answer == null || answer.trim().isEmpty) {
        final detail = data is Map ? data['error']?.toString() : null;
        throw Exception(detail ?? 'Rex returned an empty response.');
      }
      if (!mounted) return;
      setState(() => _messages.add(_RexMessage(text: answer, fromRex: true)));
    } catch (error) {
      if (!mounted) return;
      setState(() => _messages.add(_RexMessage(
        text: 'Rex could not respond: ${error.toString()}',
        fromRex: true,
        isNotice: true,
      )));
    } finally {
      if (mounted) {
        setState(() => _sending = false);
        _jumpToBottom();
      }
    }
  }

  void _jumpToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          Container(
            width: 36, height: 36,
            decoration: BoxDecoration(
              color: const Color(0xFFC9A96E).withValues(alpha: .16),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.auto_awesome, color: Color(0xFFC9A96E), size: 19),
          ),
          const SizedBox(width: 10),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Rex', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              Text('NEXORA AI', style: TextStyle(fontSize: 10, letterSpacing: 1.5)),
            ],
          ),
        ]),
      ),
      body: Column(children: [
        Expanded(
          child: ListView.builder(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
            itemCount: _messages.length + (_sending ? 1 : 0),
            itemBuilder: (context, index) {
              if (index == _messages.length) {
                return const Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                  ),
                );
              }
              final message = _messages[index];
              return Align(
                alignment: message.fromRex ? Alignment.centerLeft : Alignment.centerRight,
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 520),
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
                  decoration: BoxDecoration(
                    color: message.fromRex
                      ? colors.surfaceContainerHighest
                      : const Color(0xFFC9A96E),
                    borderRadius: BorderRadius.circular(18),
                    border: message.isNotice
                      ? Border.all(color: colors.outlineVariant)
                      : null,
                  ),
                  child: Text(
                    message.text,
                    style: TextStyle(
                      color: message.fromRex ? colors.onSurface : const Color(0xFF101010),
                      height: 1.4,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              IconButton(
                tooltip: 'Add attachment',
                onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Attachments for Rex will be enabled with the AI service.')),
                ),
                icon: const Icon(Icons.add_circle_outline),
              ),
              Expanded(
                child: TextField(
                  controller: _controller,
                  readOnly: _useNexoraKeyboard,
                  onTap: _useNexoraKeyboard ? () => setState(() => _showNexoraKeyboard = true) : null,
                  minLines: 1,
                  maxLines: 5,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  decoration: InputDecoration(
                    hintText: 'Message Rex…',
                    filled: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filled(
                tooltip: 'Send message',
                onPressed: _sending ? null : _send,
                icon: const Icon(Icons.arrow_upward),
              ),
            ]),
          ),
        ),
        if (_useNexoraKeyboard && _showNexoraKeyboard)
          NexoraKeyboard(controller: _controller, onDone: () => setState(() => _showNexoraKeyboard = false)),
      ]),
    );
  }
}

class _RexMessage {
  const _RexMessage({
    required this.text,
    required this.fromRex,
    this.isNotice = false,
  });

  final String text;
  final bool fromRex;
  final bool isNotice;
}
