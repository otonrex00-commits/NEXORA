import 'package:material_ui/material_ui.dart';

/// NEXORA's mobile-only keyboard. Desktop continues to use the platform keyboard.
class NexoraKeyboard extends StatefulWidget {
  const NexoraKeyboard({
    super.key,
    required this.controller,
    this.onDone,
  });

  final TextEditingController controller;
  final VoidCallback? onDone;

  @override
  State<NexoraKeyboard> createState() => _NexoraKeyboardState();
}

class _NexoraKeyboardState extends State<NexoraKeyboard> {
  bool shifted = true;
  bool symbols = false;

  void _insert(String value) {
    final controller = widget.controller;
    final selection = controller.selection;
    final start = selection.isValid ? selection.start : controller.text.length;
    final end = selection.isValid ? selection.end : controller.text.length;
    final next = controller.text.replaceRange(start, end, value);
    controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: start + value.length),
    );
    if (shifted && !symbols && value.length == 1) setState(() => shifted = false);
  }

  void _backspace() {
    final controller = widget.controller;
    final selection = controller.selection;
    final start = selection.isValid ? selection.start : controller.text.length;
    final end = selection.isValid ? selection.end : controller.text.length;
    if (start == end && start == 0) return;
    final from = start == end ? start - 1 : start;
    controller.value = TextEditingValue(
      text: controller.text.replaceRange(from, end, ''),
      selection: TextSelection.collapsed(offset: from),
    );
  }

  Widget _key(String label, {VoidCallback? onTap, double flex = 1, bool accent = false}) {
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
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
            ),
            onPressed: onTap ?? () => _insert(shifted && !symbols ? label.toUpperCase() : label),
            child: Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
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
          ['1','2','3','4','5','6','7','8','9','0'],
          ['@','#',r',
          ['=','_','!','"',"'",':',';','?'],
        ]
      : <List<String>>[
          ['q','w','e','r','t','y','u','i','o','p'],
          ['a','s','d','f','g','h','j','k','l'],
          ['z','x','c','v','b','n','m'],
        ];
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 7, 4, 8),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          _row(rows[0]),
          _row(rows[1]),
          Row(children: [
            _key(symbols ? 'ABC' : '⇧', flex: 1.35, accent: true,
              onTap: () => setState(() { if (symbols) { symbols = false; } else { shifted = !shifted; } })),
            ...rows[2].map((key) => _key(key)),
            _key('⌫', flex: 1.35, accent: true, onTap: _backspace),
          ]),
          Row(children: [
            _key('?123', flex: 1.45, accent: true, onTap: () => setState(() => symbols = !symbols)),
            _key(',', flex: .8, onTap: () => _insert(',')),
            _key('space', flex: 5, onTap: () => _insert(' ')),
            _key('.', flex: .8, onTap: () => _insert('.')),
            _key('↵', flex: 1.45, accent: true, onTap: () {
              _insert('\n');
              widget.onDone?.call();
            }),
          ]),
        ]),
      ),
    );
  }
}
,'&','*','-','+','(',')','/'],
          ['=','_','!','"',"'",':',';','?'],
        ]
      : <List<String>>[
          ['q','w','e','r','t','y','u','i','o','p'],
          ['a','s','d','f','g','h','j','k','l'],
          ['z','x','c','v','b','n','m'],
        ];
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 7, 4, 8),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          _row(rows[0]),
          _row(rows[1]),
          Row(children: [
            _key(symbols ? 'ABC' : '⇧', flex: 1.35, accent: true,
              onTap: () => setState(() { if (symbols) { symbols = false; } else { shifted = !shifted; } })),
            ...rows[2].map((key) => _key(key)),
            _key('⌫', flex: 1.35, accent: true, onTap: _backspace),
          ]),
          Row(children: [
            _key('?123', flex: 1.45, accent: true, onTap: () => setState(() => symbols = !symbols)),
            _key(',', flex: .8, onTap: () => _insert(',')),
            _key('space', flex: 5, onTap: () => _insert(' ')),
            _key('.', flex: .8, onTap: () => _insert('.')),
            _key('↵', flex: 1.45, accent: true, onTap: () {
              _insert('\n');
              widget.onDone?.call();
            }),
          ]),
        ]),
      ),
    );
  }
}
