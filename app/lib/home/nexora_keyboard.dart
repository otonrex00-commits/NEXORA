import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/services.dart' show SystemChannels, TextInputFormatter;

/// NEXORA's mobile-only keyboard. Desktop continues to use the platform keyboard.
class NexoraKeyboard extends StatefulWidget {
  const NexoraKeyboard({
    super.key,
    required this.controller,
    this.onDone,
    this.onChanged,
    this.maxLength,
    this.inputFormatters,
  });

  final TextEditingController controller;
  final VoidCallback? onDone;
  final ValueChanged<String>? onChanged;
  final int? maxLength;
  final List<TextInputFormatter>? inputFormatters;

  @override
  State<NexoraKeyboard> createState() => _NexoraKeyboardState();
}

class _NexoraKeyboardState extends State<NexoraKeyboard> {
  bool shifted = true;
  bool symbols = false;

  Future<void> _showEmojiPicker() async {
    const emojis = ['😀','😂','🥹','😍','😘','😊','😭','😎','🤔','🙏','❤️','🔥','👍','👏','🎉','💯','🥰','😅','🤝','✨'];
    final selected = await showModalBottomSheet<String>(context: context, showDragHandle: true, builder: (ctx) => SafeArea(child: Padding(padding: const EdgeInsets.all(16), child: Wrap(spacing: 12, runSpacing: 12, children: emojis.map((emoji) => InkWell(onTap: () => Navigator.pop(ctx, emoji), borderRadius: BorderRadius.circular(12), child: SizedBox(width: 42, height: 42, child: Center(child: Text(emoji, style: const TextStyle(fontSize: 27)))))).toList()))));
    if (selected != null) _insert(selected);
  }

  void _insert(String value) {
    final controller = widget.controller;
    final selection = controller.selection;
    final start = selection.isValid ? selection.start : controller.text.length;
    final end = selection.isValid ? selection.end : controller.text.length;
    if (widget.maxLength != null &&
        controller.text.length - (end - start) + value.length > widget.maxLength!) {
      return;
    }
    final oldValue = controller.value;
    final next = controller.text.replaceRange(start, end, value);
    var nextValue = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: start + value.length),
    );
    for (final formatter in widget.inputFormatters ?? const <TextInputFormatter>[]) {
      nextValue = formatter.formatEditUpdate(oldValue, nextValue);
    }
    controller.value = nextValue;
    widget.onChanged?.call(nextValue.text);
    if (shifted && !symbols && value.length == 1) {
      setState(() => shifted = false);
    }
  }

  void _backspace() {
    final controller = widget.controller;
    final selection = controller.selection;
    final start = selection.isValid ? selection.start : controller.text.length;
    final end = selection.isValid ? selection.end : controller.text.length;
    if (start == end && start == 0) return;
    final from = start == end ? start - 1 : start;
    final oldValue = controller.value;
    var nextValue = TextEditingValue(
      text: controller.text.replaceRange(from, end, ''),
      selection: TextSelection.collapsed(offset: from),
    );
    for (final formatter in widget.inputFormatters ?? const <TextInputFormatter>[]) {
      nextValue = formatter.formatEditUpdate(oldValue, nextValue);
    }
    controller.value = nextValue;
    widget.onChanged?.call(nextValue.text);
  }

  Widget _key(
    String label, {
    VoidCallback? onTap,
    double flex = 1,
    bool accent = false,
  }) {
    return Expanded(
      flex: (flex * 10).round(),
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: SizedBox(
          height: 43,
          child: FilledButton.tonal(
            style: FilledButton.styleFrom(
              padding: EdgeInsets.zero,
              backgroundColor: accent ? const Color(0xFFC9A96E) : null,
              foregroundColor: accent ? const Color(0xFF101010) : null,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(7),
              ),
            ),
            onPressed: onTap ??
                () => _insert(
                  shifted && !symbols ? label.toUpperCase() : label,
                ),
            child: Text(
              !symbols && shifted && label.length == 1 ? label.toUpperCase() : label,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(List<String> keys) => Row(
        children: keys.map((key) => _key(key)).toList(),
      );

  @override
  Widget build(BuildContext context) {
    final rows = symbols
        ? <List<String>>[
            ['1', '2', '3', '4', '5', '6', '7', '8', '9', '0'],
            ['@', '#', '£', '&', '*', '-', '+', '(', ')', '/'],
            ['=', '_', '!', '"', "'", ':', ';', '?'],
          ]
        : <List<String>>[
            ['q', 'w', 'e', 'r', 't', 'y', 'u', 'i', 'o', 'p'],
            ['a', 's', 'd', 'f', 'g', 'h', 'j', 'k', 'l'],
            ['z', 'x', 'c', 'v', 'b', 'n', 'm'],
          ];

    return Material(
      color: Theme.of(context).colorScheme.surfaceContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 7, 4, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 26,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  IconButton(
                    tooltip: 'Hide keyboard',
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 44, minHeight: 26),
                    onPressed: NexoraKeyboardManager.hide,
                    icon: const Icon(Icons.keyboard_hide_outlined, size: 19),
                  ),
                ],
              ),
            ),
            _row(rows[0]),
            _row(rows[1]),
            Row(
              children: [
                _key(
                  symbols ? 'ABC' : '⇧',
                  flex: 1.35,
                  accent: true,
                  onTap: () => setState(() {
                    if (symbols) {
                      symbols = false;
                    } else {
                      shifted = !shifted;
                    }
                  }),
                ),
                ...rows[2].map((key) => _key(key)),
                _key('⌫', flex: 1.35, accent: true, onTap: _backspace),
              ],
            ),
            Row(
              children: [
                _key(
                  '?123',
                  flex: 1.45,
                  accent: true,
                  onTap: () => setState(() => symbols = !symbols),
                ),
                _key('😀', flex: 1.1, onTap: _showEmojiPicker),
                _key(',', flex: .8, onTap: () => _insert(',')),
                _key('space', flex: 5, onTap: () => _insert(' ')),
                _key('.', flex: .8, onTap: () => _insert('.')),
                _key(
                  '↵',
                  flex: 1.45,
                  accent: true,
                  onTap: () {
                    final done = widget.onDone;
                    if (done != null) {
                      done();
                    } else {
                      _insert('\n');
                    }
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}


class NexoraKeyboardTarget {
  const NexoraKeyboardTarget({
    required this.controller,
    this.onDone,
    this.onChanged,
    this.maxLength,
    this.inputFormatters,
  });

  final TextEditingController controller;
  final VoidCallback? onDone;
  final ValueChanged<String>? onChanged;
  final int? maxLength;
  final List<TextInputFormatter>? inputFormatters;
}

class NexoraKeyboardManager {
  NexoraKeyboardManager._();

  static final ValueNotifier<NexoraKeyboardTarget?> active =
      ValueNotifier<NexoraKeyboardTarget?>(null);

  static const double keyboardHeight = 260;

  static void show(NexoraKeyboardTarget target) {
    active.value = target;
    SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
  }

  static void hide() => active.value = null;

  static void hideFor(TextEditingController controller) {
    if (identical(active.value?.controller, controller)) hide();
  }
}

/// A single keyboard host sits above every route, so all app forms share the
/// same mobile keyboard instead of opening multiple inline keyboards.
class NexoraKeyboardOverlay extends StatelessWidget {
  const NexoraKeyboardOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<NexoraKeyboardTarget?>(
      valueListenable: NexoraKeyboardManager.active,
      builder: (context, target, _) {
        if (target == null) return const SizedBox.shrink();
        return Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: SafeArea(
            top: false,
            child: Material(
              elevation: 18,
              color: Theme.of(context).colorScheme.surfaceContainer,
              child: NexoraKeyboard(
                controller: target.controller,
                onDone: target.onDone == null
                  ? null
                  : () {
                      target.onDone?.call();
                      NexoraKeyboardManager.hide();
                    },
                onChanged: target.onChanged,
                maxLength: target.maxLength,
                inputFormatters: target.inputFormatters,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Drop-in TextField replacement. On iOS/Android it uses the shared NEXORA
/// keyboard; desktop keeps the native keyboard and input behavior.
class NexoraInputField extends StatefulWidget {
  const NexoraInputField({
    super.key,
    this.controller,
    this.decoration = const InputDecoration(),
    this.minLines,
    this.maxLines = 1,
    this.maxLength,
    this.enabled = true,
    this.readOnly = false,
    this.obscureText = false,
    this.autocorrect = true,
    this.enableSuggestions = true,
    this.autofocus = false,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.onSubmitted,
    this.onChanged,
    this.onTap,
    this.textCapitalization = TextCapitalization.none,
    this.focusNode,
    this.style,
    this.inputFormatters,
    this.expands = false,
    this.textAlign = TextAlign.start,
    this.enableInteractiveSelection,
    this.enableNexoraKeyboard = false,
  });

  final TextEditingController? controller;
  final InputDecoration decoration;
  final int? minLines;
  final int? maxLines;
  final int? maxLength;
  final bool enabled;
  final bool readOnly;
  final bool obscureText;
  final bool autocorrect;
  final bool enableSuggestions;
  final bool autofocus;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onTap;
  final TextCapitalization textCapitalization;
  final FocusNode? focusNode;
  final TextStyle? style;
  final List<TextInputFormatter>? inputFormatters;
  final bool expands;
  final TextAlign textAlign;
  final bool? enableInteractiveSelection;
  final bool enableNexoraKeyboard;

  @override
  State<NexoraInputField> createState() => _NexoraInputFieldState();
}

class _NexoraInputFieldState extends State<NexoraInputField> {
  late TextEditingController _controller;
  bool _ownsController = false;

  bool get _isMobile =>
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.android;

  bool get _usesNexoraKeyboard =>
      _isMobile && widget.enableNexoraKeyboard && !widget.readOnly && widget.enabled;

  @override
  void initState() {
    super.initState();
    _setController();
    if (widget.autofocus && _usesNexoraKeyboard) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showKeyboard();
      });
    }
  }

  void _setController() {
    if (widget.controller == null) {
      _controller = TextEditingController();
      _ownsController = true;
    } else {
      _controller = widget.controller!;
      _ownsController = false;
    }
  }

  @override
  void didUpdateWidget(covariant NexoraInputField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      if (_ownsController) _controller.dispose();
      _setController();
    }
  }

  @override
  void dispose() {
    NexoraKeyboardManager.hideFor(_controller);
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  void _showKeyboard() {
    if (!_usesNexoraKeyboard) return;
    widget.onTap?.call();
    NexoraKeyboardManager.show(NexoraKeyboardTarget(
      controller: _controller,
      onDone: widget.onSubmitted != null
          ? () => widget.onSubmitted!(_controller.text)
          : widget.maxLines == 1
              ? NexoraKeyboardManager.hide
              : null,
      onChanged: widget.onChanged,
      maxLength: widget.maxLength,
      inputFormatters: widget.inputFormatters,
    ));
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _controller,
    focusNode: widget.focusNode,
    decoration: widget.decoration,
    minLines: widget.minLines,
    maxLines: widget.maxLines,
    maxLength: widget.maxLength,
    enabled: widget.enabled,
    readOnly: widget.readOnly || _usesNexoraKeyboard,
    showCursor: _usesNexoraKeyboard,
    obscureText: widget.obscureText,
    autocorrect: widget.autocorrect,
    enableSuggestions: widget.enableSuggestions,
    autofocus: widget.autofocus && !_usesNexoraKeyboard,
    keyboardType: widget.keyboardType,
    textInputAction: widget.textInputAction,
    autofillHints: widget.autofillHints,
    onSubmitted: widget.onSubmitted,
    onChanged: _usesNexoraKeyboard ? null : widget.onChanged,
    onTap: _usesNexoraKeyboard ? _showKeyboard : widget.onTap,
    textCapitalization: widget.textCapitalization,
    style: widget.style,
    inputFormatters: _usesNexoraKeyboard ? null : widget.inputFormatters,
    expands: widget.expands,
    textAlign: widget.textAlign,
    enableInteractiveSelection: widget.enableInteractiveSelection,
  );
}
