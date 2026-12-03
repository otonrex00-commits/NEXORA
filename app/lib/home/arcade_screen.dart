import 'package:material_ui/material_ui.dart';

class ArcadeScreen extends StatefulWidget {
  const ArcadeScreen({super.key});
  @override
  State<ArcadeScreen> createState() => _ArcadeScreenState();
}

class _ArcadeScreenState extends State<ArcadeScreen> {
  List<String?> cells = List<String?>.filled(9, null);
  String turn = 'X';
  String? winner;
  int xScore = 0;
  int oScore = 0;
  int draws = 0;

  static const wins = [
    [0,1,2],[3,4,5],[6,7,8],[0,3,6],[1,4,7],[2,5,8],[0,4,8],[2,4,6],
  ];

  void play(int index) {
    if (cells[index] != null || winner != null) return;
    setState(() {
      cells[index] = turn;
      for (final line in wins) {
        if (cells[line[0]] == turn && cells[line[1]] == turn && cells[line[2]] == turn) {
          winner = turn;
          if (turn == 'X') { xScore++; } else { oScore++; }
          return;
        }
      }
      if (cells.every((cell) => cell != null)) {
        winner = 'draw';
        draws++;
      } else {
        turn = turn == 'X' ? 'O' : 'X';
      }
    });
  }

  void reset() => setState(() {
    cells = List<String?>.filled(9, null);
    turn = 'X';
    winner = null;
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('NEXORA ARCADE')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      const Text('Two-player local game', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      const Text('Take turns on the same device. Online multiplayer will be added with player matchmaking.'),
      const SizedBox(height: 20),
      Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
        _score(context, 'Player X', xScore), _score(context, 'Draws', draws), _score(context, 'Player O', oScore),
      ]),
      const SizedBox(height: 20),
      Center(child: Text(
        winner == null ? "Player $turn's turn" : winner == 'draw' ? 'Round drawn' : 'Player $winner wins',
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
      )),
      const SizedBox(height: 14),
      GridView.builder(
        shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 8, mainAxisSpacing: 8),
        itemCount: 9,
        itemBuilder: (context, index) => FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
            foregroundColor: cells[index] == 'X'
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context).colorScheme.secondary,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          onPressed: () => play(index),
          child: Text(cells[index] ?? '', style: const TextStyle(fontSize: 42, fontWeight: FontWeight.w800)),
        ),
      ),
      const SizedBox(height: 18),
      FilledButton.icon(onPressed: reset, icon: const Icon(Icons.refresh), label: const Text('New round')),
      const SizedBox(height: 24),
      const Text('More games', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      const Card(child: ListTile(leading: Icon(Icons.extension_outlined), title: Text('Puzzle challenges'), subtitle: Text('Planned game mode'))),
      const Card(child: ListTile(leading: Icon(Icons.text_fields_outlined), title: Text('Word games'), subtitle: Text('Planned game mode'))),
      const Card(child: ListTile(leading: Icon(Icons.bubble_chart_outlined), title: Text('Bubble arcade'), subtitle: Text('Planned game mode'))),
    ]),
  );

  Widget _score(BuildContext context, String label, int value) => Column(children: [
    Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
    Text('$value', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
  ]);
}
