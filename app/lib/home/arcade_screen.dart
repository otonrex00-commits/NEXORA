import 'package:material_ui/material_ui.dart';

class ArcadeScreen extends StatefulWidget {
  const ArcadeScreen({super.key});
  @override
  State<ArcadeScreen> createState() => _ArcadeScreenState();
}

class _ArcadeScreenState extends State<ArcadeScreen> {
  static const wins = <List<int>>[
    [0,1,2],[3,4,5],[6,7,8],[0,3,6],[1,4,7],[2,5,8],[0,4,8],[2,4,6],
  ];
  List<String?> cells = List<String?>.filled(9, null);
  String turn = 'X';
  String? winner;
  bool computerMode = true;
  int xScore = 0, oScore = 0, draws = 0;

  String? result(List<String?> board) {
    for (final line in wins) {
      final mark = board[line[0]];
      if (mark != null && mark == board[line[1]] && mark == board[line[2]]) return mark;
    }
    return board.every((cell) => cell != null) ? 'draw' : null;
  }

  void finishRound() {
    winner = result(cells);
    if (winner == 'X') xScore++;
    if (winner == 'O') oScore++;
    if (winner == 'draw') draws++;
  }

  void play(int index) {
    if (winner != null || cells[index] != null || (computerMode && turn == 'O')) return;
    setState(() {
      cells[index] = turn;
      finishRound();
      if (winner == null) {
        turn = turn == 'X' ? 'O' : 'X';
        if (computerMode && turn == 'O') {
          final move = bestMove();
          if (move != null) {
            cells[move] = 'O';
            finishRound();
            if (winner == null) turn = 'X';
          }
        }
      }
    });
  }

  int? bestMove() {
    var best = -100;
    int? move;
    for (var i = 0; i < 9; i++) {
      if (cells[i] != null) continue;
      cells[i] = 'O';
      final score = minimax(false, 0);
      cells[i] = null;
      if (score > best) { best = score; move = i; }
    }
    return move;
  }

  int minimax(bool computerTurn, int depth) {
    final state = result(cells);
    if (state == 'O') return 10 - depth;
    if (state == 'X') return depth - 10;
    if (state == 'draw') return 0;
    var best = computerTurn ? -100 : 100;
    for (var i = 0; i < 9; i++) {
      if (cells[i] != null) continue;
      cells[i] = computerTurn ? 'O' : 'X';
      final score = minimax(!computerTurn, depth + 1);
      cells[i] = null;
      best = computerTurn
          ? (score > best ? score : best)
          : (score < best ? score : best);
    }
    return best;
  }

  void newRound() => setState(() {
    cells = List<String?>.filled(9, null);
    turn = 'X';
    winner = null;
  });

  void resetScores() => setState(() {
    xScore = 0; oScore = 0; draws = 0;
    cells = List<String?>.filled(9, null);
    turn = 'X'; winner = null;
  });

  void setMode(bool againstComputer) => setState(() {
    computerMode = againstComputer;
    cells = List<String?>.filled(9, null);
    turn = 'X'; winner = null;
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final status = winner == null
        ? (turn == 'X' ? 'Your turn' : (computerMode ? 'Computer turn' : "Player O's turn"))
        : winner == 'draw' ? 'Round drawn'
        : computerMode ? (winner == 'X' ? 'You won' : 'Computer won') : 'Player $winner won';
    return Scaffold(
      appBar: AppBar(title: const Text('NEXORA ARCADE')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Text('Play. Compete. Improve.',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text('Quick games for a break or a friendly challenge.',
            style: TextStyle(color: colors.onSurfaceVariant)),
        const SizedBox(height: 18),
        Card(child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('TIC-TAC-TOE', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            Wrap(spacing: 8, children: [
              ChoiceChip(label: const Text('Play computer'), selected: computerMode, onSelected: (_) => setMode(true)),
              ChoiceChip(label: const Text('Two players'), selected: !computerMode, onSelected: (_) => setMode(false)),
            ]),
            const SizedBox(height: 16),
            Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
              score(context, computerMode ? 'You (X)' : 'Player X', xScore),
              score(context, 'Draws', draws),
              score(context, computerMode ? 'Computer (O)' : 'Player O', oScore),
            ]),
            const SizedBox(height: 18),
            Center(child: Text(status, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
            const SizedBox(height: 14),
            GridView.builder(
              shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 8, mainAxisSpacing: 8),
              itemCount: 9,
              itemBuilder: (context, index) {
                final mark = cells[index];
                final winning = winner != null && winner != 'draw' &&
                    wins.any((line) => line.contains(index) && line.every((cell) => cells[cell] == winner));
                return Semantics(
                  label: mark == null ? 'Empty square ${index + 1}' : 'Square ${index + 1}, $mark',
                  button: true,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: winning ? colors.primaryContainer : colors.surfaceContainerHighest,
                      foregroundColor: mark == 'X' ? colors.primary : colors.secondary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () => play(index),
                    child: Text(mark ?? '', style: const TextStyle(fontSize: 42, fontWeight: FontWeight.w800)),
                  ),
                );
              },
            ),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: FilledButton.icon(onPressed: newRound, icon: const Icon(Icons.refresh), label: const Text('New round'))),
              const SizedBox(width: 8),
              IconButton(tooltip: 'Reset scores', onPressed: resetScores, icon: const Icon(Icons.restart_alt)),
            ]),
          ]),
        )),
        const SizedBox(height: 22),
        Text('MORE GAMES', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        gameTile(context, Icons.extension_outlined, 'NEXORA MATCH', 'Match-three puzzle with levels and score progression'),
        gameTile(context, Icons.bubble_chart_outlined, 'BLAST', 'Bubble shooter with target-based rounds'),
        gameTile(context, Icons.text_fields_outlined, 'WORDS', 'Word puzzles, timed rounds and daily challenges'),
        gameTile(context, Icons.emoji_events_outlined, 'CHALLENGES', 'Compete with friends and compare scores'),
      ]),
    );
  }

  Widget gameTile(BuildContext context, IconData icon, String title, String description) => Card(
    child: ListTile(
      leading: Icon(icon, size: 28),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(description),
      trailing: Text('In development', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 11)),
    ),
  );

  Widget score(BuildContext context, String label, int value) => Column(children: [
    Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
    Text('$value', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
  ]);
}
