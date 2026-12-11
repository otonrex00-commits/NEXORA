import 'dart:async';
import 'dart:convert';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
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
  final stt.SpeechToText _speech = stt.SpeechToText();
  final FlutterTts _tts = FlutterTts();
  final List<_RexMessage> _messages = [
    const _RexMessage(text: 'Hi, I’m Rex. What can I do for you?', fromRex: true),
  ];
  bool _sending = false;
  bool _speechAvailable = false;
  bool _listening = false;
  bool _speaking = false;
  bool _speakReplies = true;
  String? _voiceError;

  @override
  void initState() {
    super.initState();
    _initializeVoice();
  }

  Future<void> _initializeVoice() async {
    try {
      final available = await _speech.initialize(
        onStatus: (status) {
          if (!mounted) return;
          setState(() => _listening = status == 'listening');
        },
        onError: (error) {
          if (!mounted) return;
          setState(() {
            _listening = false;
            _voiceError = error.errorMsg;
          });
        },
      );
      if (mounted) setState(() => _speechAvailable = available);
      if (!available && mounted) {
        setState(() => _voiceError = 'Speech recognition is not supported or permission was denied.');
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _speechAvailable = false;
          _voiceError = 'Speech recognition is unavailable. Check microphone and speech permissions.';
        });
      }
    }
    // Keep speech input independent from text-to-speech: a device may support
    // recognition even when its selected TTS engine cannot initialize.
    try {
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.48);
      await _tts.setVolume(1.0);
      await _tts.awaitSpeakCompletion(true);
    } catch (_) {
      if (mounted) setState(() => _voiceError = 'Spoken replies are unavailable on this device.');
    }
  }

  Future<void> _toggleListening() async {
    if (_sending) return;
    if (_listening) {
      await _speech.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    if (!_speechAvailable) {
      await _initializeVoice();
      if (!_speechAvailable) {
        if (mounted) setState(() => _voiceError = 'Speech recognition is not supported or permission was denied.');
        return;
      }
    }
    try {
      await _tts.stop();
      await _speech.listen(
        options: stt.SpeechListenOptions(
          listenFor: const Duration(seconds: 45),
          pauseFor: const Duration(seconds: 4),
          listenMode: stt.ListenMode.dictation,
          partialResults: true,
        ),
        onResult: (result) {
          if (!mounted) return;
          setState(() {
            _controller.text = result.recognizedWords;
            _controller.selection = TextSelection.collapsed(offset: _controller.text.length);
            _voiceError = null;
          });
        },
      );
      if (mounted) setState(() => _listening = true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _listening = false;
          _voiceError = 'Could not start the microphone. Check app permissions.';
        });
      }
    }
  }

  Future<void> _speak(String text) async {
    if (!_speakReplies || !mounted) return;
    try {
      await _tts.stop();
      if (!mounted) return;
      setState(() => _speaking = true);
      await _tts.speak(text);
    } catch (_) {
      if (mounted) setState(() => _voiceError = 'Rex could not play the spoken reply.');
    } finally {
      if (mounted) setState(() => _speaking = false);
    }
  }

  Future<void> _stopSpeaking() async {
    await _tts.stop();
    if (mounted) setState(() => _speaking = false);
  }

  @override
  void dispose() {
    unawaited(_speech.stop());
    unawaited(_tts.stop());
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    if (_listening) await _speech.stop();
    await _stopSpeaking();
    setState(() {
      _messages.add(_RexMessage(text: text, fromRex: false));
      _controller.clear();
      _sending = true;
      _voiceError = null;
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
      _jumpToBottom();
      if (_speakReplies) unawaited(_speak(answer));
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
          const Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Rex', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              Text('NEXORA AI', style: TextStyle(fontSize: 10, letterSpacing: 1.5)),
            ],
          )),
          IconButton(
            tooltip: _speakReplies ? 'Turn spoken replies off' : 'Turn spoken replies on',
            onPressed: () {
              final enabled = !_speakReplies;
              setState(() => _speakReplies = enabled);
              if (!enabled) _stopSpeaking();
            },
            icon: Icon(_speakReplies ? Icons.volume_up_outlined : Icons.volume_off_outlined),
          ),
          if (_speaking)
            IconButton(
              tooltip: 'Stop Rex speaking',
              onPressed: _stopSpeaking,
              icon: const Icon(Icons.stop_circle_outlined),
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
                    color: message.fromRex ? colors.surfaceContainerHighest : const Color(0xFFC9A96E),
                    borderRadius: BorderRadius.circular(18),
                    border: message.isNotice ? Border.all(color: colors.outlineVariant) : null,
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
        if (_listening || _voiceError != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(children: [
              if (_listening) const Icon(Icons.graphic_eq, size: 17, color: Color(0xFFC9A96E)),
              if (_listening) const SizedBox(width: 8),
              Expanded(child: Text(
                _listening ? 'Listening… speak now, then tap the microphone to finish.' : _voiceError!,
                style: TextStyle(color: _listening ? colors.primary : colors.error, fontSize: 12),
              )),
              if (_voiceError != null)
                IconButton(
                  tooltip: 'Dismiss voice message',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() => _voiceError = null),
                  icon: const Icon(Icons.close, size: 18),
                ),
            ]),
          ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              IconButton.filledTonal(
                tooltip: _listening ? 'Stop listening' : 'Speak to Rex',
                onPressed: _sending ? null : _toggleListening,
                icon: Icon(_listening ? Icons.stop : Icons.mic_none),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: NexoraInputField(
                  controller: _controller,
                  minLines: 1,
                  maxLines: 5,
                  enableNexoraKeyboard: true,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  decoration: InputDecoration(
                    hintText: _listening ? 'Listening…' : 'Message Rex…',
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
