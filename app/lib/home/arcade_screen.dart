import 'dart:math';
import 'package:material_ui/material_ui.dart';
import '../services/online_games_service.dart';

enum _Mode { hub, duel, match, blast, words }

class ArcadeScreen extends StatefulWidget {
  const ArcadeScreen({super.key, this.initialGame, this.challengeId});
  final String? initialGame;
  final String? challengeId;
  @override
  State<ArcadeScreen> createState() => _ArcadeScreenState();
}

class _ArcadeScreenState extends State<ArcadeScreen> {
  static const _lines = <List<int>>[
    [0,1,2],[3,4,5],[6,7,8],[0,3,6],[1,4,7],[2,5,8],[0,4,8],[2,4,6],
  ];
  static const _colors = <Color>[
    Color(0xFF4D9DE0), Color(0xFFE07A5F), Color(0xFF81B29A),
    Color(0xFFC49A42), Color(0xFF9B8AC4),
  ];
  static const _words = <Map<String, Object>>[
    {'letters':'R X E','answer':'REX','choices':['REX','RED','ORE','RAY']},
    {'letters':'R A C E','answer':'CARE','choices':['RACE','CARE','ACRE','CERA']},
    {'letters':'M A E G','answer':'GAME','choices':['MAGE','GAME','MEGA','GEMA']},
    {'letters':'D U O L','answer':'LOUD','choices':['DUOL','DULL','LOUD','LUDO']},
    {'letters':'T A C H','answer':'CHAT','choices':['CHAT','HAT','CATH','THAT']},
  ];

  final Random _random = Random();
  _Mode _mode = _Mode.hub;

  String get _gameKey => switch (_mode) {
    _Mode.duel => 'duel',
    _Mode.match => 'nexora_match',
    _Mode.blast => 'blast',
    _Mode.words => 'words',
    _Mode.hub => 'nexora_match',
  };

  Future<void> _submitChallengeScore(int score) async {
    if (_challengeScoreSubmitted) return;
    _challengeScoreSubmitted = true;
    try {
      final service = OnlineGamesService();
      final result = widget.challengeId == null
          ? await service.submitSoloScore(gameKey: _gameKey, score: score)
          : await service.submitScore(challengeId: widget.challengeId!, score: score);
      if (mounted) {
        final message = widget.challengeId == null
            ? 'Your score is synced to your Nexora account.'
            : result == 'completed'
                ? 'Challenge completed. Your rewards are synced.'
                : 'Score saved. Waiting for your friend to finish.';
        setState(() => _challengeMessage = message);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (e) {
      _challengeScoreSubmitted = false;
      if (mounted) setState(() => _challengeMessage = 'Score could not sync: $e');
    }
  }

  // Tic-tac-toe
  List<String?> _cells = List<String?>.filled(9, null);
  String _turn = 'X';
  String? _winner;
  bool _computer = true;
  int _xScore = 0, _oScore = 0, _draws = 0;

  // Match-three and Blast boards
  List<int> _match = <int>[];
  List<int> _blast = <int>[];
  int? _selected;
  int _matchScore = 0, _matchMoves = 20, _matchLevel = 1;
  int _blastScore = 0, _blastMoves = 18;

  // Word game
  int _wordIndex = 0, _wordScore = 0, _wordStreak = 0, _wordRoundsPlayed = 0;
  bool _challengeScoreSubmitted = false;
  String? _challengeMessage;
  String? _wordFeedback;

  @override
  void initState() {
    super.initState();
    _mode = switch (widget.initialGame) {
      'duel' => _Mode.duel,
      'nexora_match' => _Mode.match,
      'blast' => _Mode.blast,
      'words' => _Mode.words,
      _ => _Mode.hub,
    };
    _match = _newBoard();
    _blast = _newBoard();
  }

  List<int> _newBoard() {
    List<int> board;
    var tries = 0;
    do {
      board = List<int>.generate(36, (_) => _random.nextInt(_colors.length));
      tries++;
    } while (_matches(board).isNotEmpty && tries < 100);
    return board;
  }

  String get _title => switch (_mode) {
    _Mode.hub => 'NEXORA ARCADE',
    _Mode.duel => 'DUEL',
    _Mode.match => 'NEXORA MATCH',
    _Mode.blast => 'BLAST',
    _Mode.words => 'WORDS',
  };

  void _open(_Mode mode) => setState(() {
    if (widget.challengeId == null) _challengeScoreSubmitted = false;
    _mode = mode;
    if (mode == _Mode.duel) _resetDuelBoard();
    if (mode == _Mode.match) _resetMatch();
    if (mode == _Mode.blast) _resetBlast();
  });

  String? _duelResult() {
    for (final line in _lines) {
      final mark = _cells[line[0]];
      if (mark != null && mark == _cells[line[1]] && mark == _cells[line[2]]) return mark;
    }
    return _cells.every((cell) => cell != null) ? 'draw' : null;
  }

  void _finishDuel() {
    _winner = _duelResult();
    if (_winner == 'X') _xScore++;
    if (_winner == 'O') _oScore++;
    if (_winner == 'draw') _draws++;
  }

  void _playDuel(int index) {
    if (_winner != null || _cells[index] != null || (_computer && _turn == 'O')) return;
    setState(() {
      _cells[index] = _turn;
      _finishDuel();
      if (_winner == null) {
        _turn = _turn == 'X' ? 'O' : 'X';
        if (_computer && _turn == 'O') {
          final move = _bestMove();
          if (move != null) {
            _cells[move] = 'O';
            _finishDuel();
            if (_winner == null) _turn = 'X';
          }
        }
      }
    });
    if (_winner != null) _submitChallengeScore(_winner == 'X' ? 3 : (_winner == 'draw' ? 1 : 0));
  }

  int? _bestMove() {
    var best = -100;
    int? move;
    for (var i = 0; i < 9; i++) {
      if (_cells[i] != null) continue;
      _cells[i] = 'O';
      final score = _minimax(false, 0);
      _cells[i] = null;
      if (score > best) { best = score; move = i; }
    }
    return move;
  }

  int _minimax(bool computerTurn, int depth) {
    final result = _duelResult();
    if (result == 'O') return 10 - depth;
    if (result == 'X') return depth - 10;
    if (result == 'draw') return 0;
    var best = computerTurn ? -100 : 100;
    for (var i = 0; i < 9; i++) {
      if (_cells[i] != null) continue;
      _cells[i] = computerTurn ? 'O' : 'X';
      final score = _minimax(!computerTurn, depth + 1);
      _cells[i] = null;
      final candidate = computerTurn ? max(best, score) : min(best, score);
      best = candidate.toInt();
    }
    return best;
  }

  void _resetDuelBoard() {
    if (widget.challengeId == null) _challengeScoreSubmitted = false;
    _cells = List<String?>.filled(9, null);
    _turn = 'X';
    _winner = null;
  }

  void _newDuelRound() => setState(_resetDuelBoard);
  void _resetDuelScores() => setState(() {
    _xScore = 0; _oScore = 0; _draws = 0;
    _resetDuelBoard();
  });

  // Match-three: adjacent swap, line detection, cascade and gravity.
  List<int> _matches(List<int> board) {
    final found = <int>{};
    for (var row = 0; row < 6; row++) {
      var col = 0;
      while (col < 6) {
        final start = row * 6 + col;
        var end = col + 1;
        while (end < 6 && board[row * 6 + end] == board[start]) { end++; }
        if (board[start] >= 0 && end - col >= 3) {
          for (var c = col; c < end; c++) { found.add(row * 6 + c); }
        }
        col = end;
      }
    }
    for (var col = 0; col < 6; col++) {
      var row = 0;
      while (row < 6) {
        final start = row * 6 + col;
        var end = row + 1;
        while (end < 6 && board[end * 6 + col] == board[start]) { end++; }
        if (board[start] >= 0 && end - row >= 3) {
          for (var r = row; r < end; r++) { found.add(r * 6 + col); }
        }
        row = end;
      }
    }
    return found.toList();
  }

  bool _adjacent(int a, int b) =>
      (a ~/ 6 == b ~/ 6 && (a % 6 - b % 6).abs() == 1) ||
      (a % 6 == b % 6 && (a ~/ 6 - b ~/ 6).abs() == 1);

  void _drop(List<int> board) {
    for (var col = 0; col < 6; col++) {
      final remaining = <int>[];
      for (var row = 5; row >= 0; row--) {
        final value = board[row * 6 + col];
        if (value >= 0) remaining.add(value);
      }
      for (var row = 5; row >= 0; row--) {
        final offset = 5 - row;
        board[row * 6 + col] = offset < remaining.length
            ? remaining[offset] : _random.nextInt(_colors.length);
      }
    }
  }

  void _tapMatch(int index) {
    if (_matchMoves <= 0) return;
    setState(() {
      if (_selected == null) { _selected = index; return; }
      final first = _selected!;
      if (first == index) { _selected = null; return; }
      if (!_adjacent(first, index)) { _selected = index; return; }
      final temp = _match[first];
      _match[first] = _match[index];
      _match[index] = temp;
      _selected = null;
      var found = _matches(_match);
      if (found.isEmpty) {
        final rollback = _match[first];
        _match[first] = _match[index];
        _match[index] = rollback;
        return;
      }
      _matchMoves--;
      var cascade = 1;
      while (found.isNotEmpty && cascade <= 10) {
        _matchScore += found.length * 10 * cascade;
        for (final cell in found) { _match[cell] = -1; }
        _drop(_match);
        found = _matches(_match);
        cascade++;
      }
      _matchLevel = (_matchScore ~/ 500) + 1;
    });
    if (_matchMoves == 0) _submitChallengeScore(_matchScore);
  }

  void _resetMatch() {
    if (widget.challengeId == null) _challengeScoreSubmitted = false;
    _match = _newBoard();
    _selected = null;
    _matchScore = 0;
    _matchMoves = 20;
    _matchLevel = 1;
  }

  // Blast: flood-fill a connected colour group and remove it.
  Set<int> _blastGroup(int start) {
    if (_blast[start] < 0) return <int>{};
    final color = _blast[start];
    final found = <int>{start};
    final queue = <int>[start];
    while (queue.isNotEmpty) {
      final current = queue.removeLast();
      final neighbors = <int>[
        if (current % 6 > 0) current - 1,
        if (current % 6 < 5) current + 1,
        if (current ~/ 6 > 0) current - 6,
        if (current ~/ 6 < 5) current + 6,
      ];
      for (final next in neighbors) {
        if (!found.contains(next) && _blast[next] == color) {
          found.add(next);
          queue.add(next);
        }
      }
    }
    return found;
  }

  void _tapBlast(int index) {
    if (_blastMoves <= 0) return;
    final group = _blastGroup(index);
    if (group.length < 3) return;
    setState(() {
      _blastMoves--;
      _blastScore += group.length * group.length * 5;
      for (final cell in group) { _blast[cell] = -1; }
      _drop(_blast);
    });
    if (_blastMoves == 0) _submitChallengeScore(_blastScore);
  }

  void _resetBlast() {
    if (widget.challengeId == null) _challengeScoreSubmitted = false;
    _blast = _newBoard();
    _blastScore = 0;
    _blastMoves = 18;
  }

  void _answerWord(String choice) {
    final round = _words[_wordIndex];
    final answer = round['answer']! as String;
    setState(() {
      if (choice == answer) {
        final earned = 100 + (_wordStreak * 20);
        _wordScore += earned;
        _wordStreak++;
        _wordFeedback = 'Correct — +$earned points';
      } else {
        _wordStreak = 0;
        _wordFeedback = 'Not quite. The answer was ' + answer + '.';
      }
      _wordIndex = (_wordIndex + 1) % _words.length;
      _wordRoundsPlayed++;
    });
    if (_wordRoundsPlayed >= 5) _submitChallengeScore(_wordScore);
  }

  void _resetWords() => setState(() {
    if (widget.challengeId == null) _challengeScoreSubmitted = false;
    _wordIndex = 0; _wordScore = 0; _wordStreak = 0; _wordRoundsPlayed = 0; _wordFeedback = null;
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: _mode == _Mode.hub ? null : IconButton(
        tooltip: 'Back to games',
        icon: const Icon(Icons.arrow_back),
        onPressed: () => setState(() => _mode = _Mode.hub),
      ),
      title: Text(_title),
    ),
    body: switch (_mode) {
      _Mode.hub => _hub(),
      _Mode.duel => _duel(),
      _Mode.match => _tileGame(
        board: _match, score: _matchScore, moves: _matchMoves,
        subtitle: 'Level $_matchLevel · Match 3 or more tiles',
        onTap: _tapMatch, onReset: () => setState(_resetMatch),
        selected: _selected,
        instructions: 'Select a tile, then an adjacent tile. Invalid swaps are returned.',
      ),
      _Mode.blast => _tileGame(
        board: _blast, score: _blastScore, moves: _blastMoves,
        subtitle: 'Pop connected groups of 3 or more',
        onTap: _tapBlast, onReset: () => setState(_resetBlast),
        isBlast: true, roundOver: _blastMoves == 0,
        instructions: 'Tap a connected group of at least three. Larger groups score more.',
      ),
      _Mode.words => _wordGame(),
    },
  );

  Widget _hub() {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (widget.challengeId != null && _challengeMessage != null)
          Card(child: Padding(padding: const EdgeInsets.all(12),
            child: Text(_challengeMessage!))),
        Text('Play. Compete. Improve.',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text('Quick games for a break, a challenge or a little practice.',
          style: TextStyle(color: muted)),
        const SizedBox(height: 18),
        const _OnlineGamesDashboard(),
        const SizedBox(height: 18),
        _gameCard(Icons.grid_3x3, 'DUEL', 'Tic-tac-toe against the computer or another person on this device.', () => _open(_Mode.duel)),
        _gameCard(Icons.extension_outlined, 'NEXORA MATCH', 'Swap adjacent tiles, clear matches and build your score.', () => _open(_Mode.match)),
        _gameCard(Icons.bubble_chart_outlined, 'BLAST', 'Pop connected groups of three or more matching tiles.', () => _open(_Mode.blast)),
        _gameCard(Icons.text_fields_outlined, 'WORDS', 'Solve scrambled words and build a consecutive-answer streak.', () => _open(_Mode.words)),
        const SizedBox(height: 12),
        Card(child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.groups_outlined),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('FRIEND CHALLENGES', style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('Online invitations, shared leaderboards and cross-device rewards are not connected yet. Scores are currently local to this device.',
                style: TextStyle(color: muted, fontSize: 13)),
            ])),
          ]),
        )),
      ],
    );
  }

  Widget _gameCard(IconData icon, String title, String detail, VoidCallback onTap) => Card(
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      leading: CircleAvatar(child: Icon(icon)),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      subtitle: Padding(padding: const EdgeInsets.only(top: 4), child: Text(detail)),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    ),
  );

  Future<void> _playOnlineDuelMove(String sessionId, int cell) async {
    try {
      await OnlineGamesService().makeDuelMove(sessionId: sessionId, cell: cell);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())));
    }
  }

  Widget _onlineDuel() {
    final userId = OnlineGamesService().currentUserId;
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: OnlineGamesService().watchDuelSession(widget.challengeId!),
      builder: (context, snapshot) {
        if (snapshot.hasError) return Center(child: Text('Live DUEL unavailable: ${snapshot.error}'));
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        if (snapshot.data!.isEmpty) return const Center(
          child: Padding(padding: EdgeInsets.all(24),
            child: Text('Waiting for your friend to accept the DUEL invitation.')));
        final session = snapshot.data!.first;
        final board = List<int>.from(session['board'] as List);
        final playerX = session['player_x'].toString();
        final playerO = session['player_o'].toString();
        final turn = session['current_turn'].toString();
        final status = session['status'].toString();
        final winner = session['winner_user_id']?.toString();
        final isX = userId == playerX;
        final myTurn = turn == userId;
        final isDraw = status == 'completed' && winner == null;
        if (status == 'completed' && !_challengeScoreSubmitted) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || _challengeScoreSubmitted) return;
            _submitChallengeScore(isDraw ? 1 : (winner == userId ? 3 : 0));
          });
        }
        final colors = Theme.of(context).colorScheme;
        final lines = _lines;
        return ListView(padding: const EdgeInsets.all(20), children: [
          const Text('LIVE FRIEND DUEL', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1)),
          const SizedBox(height: 8),
          Text(status == 'completed'
              ? (isDraw ? 'The game is a draw' : winner == userId ? 'You won' : 'Your friend won')
              : myTurn ? 'Your turn' : 'Waiting for your friend',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text('You are Player ${isX ? 'X' : 'O'} · ${session['move_count']}/9 moves',
            textAlign: TextAlign.center),
          const SizedBox(height: 16),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3, crossAxisSpacing: 8, mainAxisSpacing: 8),
            itemCount: 9,
            itemBuilder: (context, index) {
              final mark = board[index] == 1 ? 'X' : board[index] == 2 ? 'O' : '';
              final winning = winner != null && mark.isNotEmpty &&
                lines.any((line) => line.contains(index) &&
                  line.every((cell) => board[cell] == board[index]));
              return FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: winning ? colors.primaryContainer : colors.surfaceContainerHighest,
                  foregroundColor: mark == 'X' ? colors.primary : colors.secondary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: status == 'active' && myTurn && board[index] == 0
                    ? () => _playOnlineDuelMove(session['id'].toString(), index)
                    : null,
                child: Text(mark, style: const TextStyle(fontSize: 42, fontWeight: FontWeight.w800)),
              );
            },
          ),
          const SizedBox(height: 12),
          Text('Moves sync live between both players. The server checks whose turn it is and prevents occupied-square moves.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall),
          if (status == 'completed')
            FilledButton.icon(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.check),
              label: const Text('Return to chat'),
            ),
        ]);
      },
    );
  }

  Widget _duel() {
    if (widget.challengeId != null) return _onlineDuel();
    final colors = Theme.of(context).colorScheme;
    final status = _winner == null
      ? (_turn == 'X' ? 'Your turn' : (_computer ? 'Computer turn' : "Player O's turn"))
      : _winner == 'draw' ? 'Round drawn'
      : _computer ? (_winner == 'X' ? 'You won' : 'Computer won') : 'Player ' + _winner! + ' won';
    return ListView(padding: const EdgeInsets.all(20), children: [
      Wrap(spacing: 8, children: [
        ChoiceChip(label: const Text('Play computer'), selected: _computer,
          onSelected: (_) => setState(() { _computer = true; _resetDuelBoard(); })),
        ChoiceChip(label: const Text('Two players'), selected: !_computer,
          onSelected: (_) => setState(() { _computer = false; _resetDuelBoard(); })),
      ]),
      const SizedBox(height: 16),
      Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
        _score(_computer ? 'You (X)' : 'Player X', _xScore),
        _score('Draws', _draws),
        _score(_computer ? 'Computer (O)' : 'Player O', _oScore),
      ]),
      const SizedBox(height: 20),
      Center(child: Text(status, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
      const SizedBox(height: 14),
      GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 8, mainAxisSpacing: 8),
        itemCount: 9,
        itemBuilder: (context, index) {
          final mark = _cells[index];
          final winning = _winner != null && _winner != 'draw' &&
            _lines.any((line) => line.contains(index) && line.every((cell) => _cells[cell] == _winner));
          return Semantics(
            label: mark == null ? 'Empty square ' + (index + 1).toString() : 'Square ' + (index + 1).toString() + ', ' + mark,
            button: true,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: winning ? colors.primaryContainer : colors.surfaceContainerHighest,
                foregroundColor: mark == 'X' ? colors.primary : colors.secondary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: () => _playDuel(index),
              child: Text(mark ?? '', style: const TextStyle(fontSize: 42, fontWeight: FontWeight.w800)),
            ),
          );
        },
      ),
      const SizedBox(height: 16),
      Row(children: [
        Expanded(child: FilledButton.icon(onPressed: _newDuelRound, icon: const Icon(Icons.refresh), label: const Text('New round'))),
        const SizedBox(width: 8),
        IconButton(tooltip: 'Reset scores', onPressed: _resetDuelScores, icon: const Icon(Icons.restart_alt)),
      ]),
    ]);
  }

  Widget _tileGame({
    required List<int> board,
    required int score,
    required int moves,
    required String subtitle,
    required ValueChanged<int> onTap,
    required VoidCallback onReset,
    required String instructions,
    int? selected,
    bool isBlast = false,
    bool roundOver = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(padding: const EdgeInsets.all(20), children: [
      Text(subtitle, style: TextStyle(color: scheme.onSurfaceVariant)),
      const SizedBox(height: 16),
      Row(children: [
        Expanded(child: _stat('SCORE', score.toString())),
        Expanded(child: _stat('MOVES LEFT', moves.toString())),
      ]),
      const SizedBox(height: 18),
      AspectRatio(aspectRatio: 1, child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 6, crossAxisSpacing: 5, mainAxisSpacing: 5),
        itemCount: board.length,
        itemBuilder: (context, index) => Semantics(
          label: 'Game tile ' + (index + 1).toString() + (index == selected ? ', selected' : ''),
          button: true,
          child: Material(
            color: board[index] < 0 ? scheme.surfaceContainerHighest : _colors[board[index]],
            borderRadius: BorderRadius.circular(isBlast ? 50 : 9),
            child: InkWell(
              borderRadius: BorderRadius.circular(isBlast ? 50 : 9),
              onTap: moves > 0 ? () => onTap(index) : null,
              child: Container(
                decoration: BoxDecoration(
                  border: index == selected ? Border.all(color: scheme.onSurface, width: 3) : null,
                  borderRadius: BorderRadius.circular(isBlast ? 50 : 9),
                ),
              ),
            ),
          ),
        ),
      )),
      if (roundOver || moves == 0)
        Padding(padding: const EdgeInsets.only(top: 14),
          child: Text('Round complete · Final score $score', textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800))),
      const SizedBox(height: 16),
      OutlinedButton.icon(onPressed: onReset, icon: const Icon(Icons.refresh), label: const Text('Restart game')),
      const SizedBox(height: 8),
      Text(instructions, textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
    ]);
  }

  Widget _wordGame() {
    final round = _words[_wordIndex];
    final choices = round['choices']! as List<String>;
    return ListView(padding: const EdgeInsets.all(20), children: [
      Row(children: [
        Expanded(child: _stat('TOTAL SCORE', _wordScore.toString())),
        Expanded(child: _stat('CURRENT STREAK', _wordStreak.toString())),
      ]),
      const SizedBox(height: 24),
      const Text('UNSCRAMBLE THE WORD', textAlign: TextAlign.center,
        style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.2)),
      const SizedBox(height: 18),
      Container(
        padding: const EdgeInsets.symmetric(vertical: 28),
        decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(18)),
        child: Text(round['letters']! as String, textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: 8)),
      ),
      const SizedBox(height: 18),
      for (final choice in choices)
        Padding(padding: const EdgeInsets.only(bottom: 8),
          child: SizedBox(width: double.infinity,
            child: OutlinedButton(onPressed: () => _answerWord(choice),
              child: Padding(padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(choice, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)))))),
      if (_wordFeedback != null)
        Padding(padding: const EdgeInsets.only(top: 12),
          child: Text(_wordFeedback!, textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w700))),
      const SizedBox(height: 12),
      OutlinedButton.icon(onPressed: _resetWords, icon: const Icon(Icons.restart_alt), label: const Text('Reset word score')),
    ]);
  }

  Widget _stat(String label, String value) => Column(children: [
    Text(label, style: TextStyle(fontSize: 11, letterSpacing: 1, color: Theme.of(context).colorScheme.onSurfaceVariant)),
    const SizedBox(height: 4),
    Text(value, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
  ]);

  Widget _score(String label, int value) => Column(children: [
    Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
    Text('$value', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
  ]);
}


class _OnlineGamesDashboard extends StatefulWidget {
  const _OnlineGamesDashboard();

  @override
  State<_OnlineGamesDashboard> createState() => _OnlineGamesDashboardState();
}

class _OnlineGamesDashboardState extends State<_OnlineGamesDashboard> {
  String _game = 'nexora_match';
  String _scope = 'global';
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _leaders = [];
  int _rewardPoints = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final service = OnlineGamesService();
      final results = await Future.wait<dynamic>([
        service.leaderboard(gameKey: _game, scope: _scope, limit: 10),
        service.rewardBalance(),
      ]);
      if (!mounted) return;
      setState(() {
        _leaders = List<Map<String, dynamic>>.from(results[0] as List);
        _rewardPoints = results[1] as int;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = e.toString(); _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(child: Text('ONLINE GAMES', style: TextStyle(fontWeight: FontWeight.w800))),
            IconButton(
              tooltip: 'Refresh leaderboard',
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh),
            ),
          ]),
          Row(children: [
            Expanded(child: DropdownButtonFormField<String>(
              value: _game,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Game'),
              items: const [
                DropdownMenuItem(value: 'duel', child: Text('DUEL')),
                DropdownMenuItem(value: 'nexora_match', child: Text('NEXORA MATCH')),
                DropdownMenuItem(value: 'blast', child: Text('BLAST')),
                DropdownMenuItem(value: 'words', child: Text('WORDS')),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() => _game = value);
                _load();
              },
            )),
            const SizedBox(width: 8),
            Expanded(child: DropdownButtonFormField<String>(
              value: _scope,
              decoration: const InputDecoration(labelText: 'Ranking'),
              items: const [
                DropdownMenuItem(value: 'global', child: Text('Global')),
                DropdownMenuItem(value: 'friends', child: Text('Friends')),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() => _scope = value);
                _load();
              },
            )),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            const Icon(Icons.stars_outlined),
            const SizedBox(width: 8),
            Text('Synced reward points: $_rewardPoints',
              style: const TextStyle(fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 10),
          if (_loading)
            const Center(child: Padding(
              padding: EdgeInsets.all(12),
              child: CircularProgressIndicator(),
            ))
          else if (_error != null)
            Text('Online games are unavailable: $_error',
              style: TextStyle(color: Theme.of(context).colorScheme.error))
          else if (_leaders.isEmpty)
            const Text('No scores have been synced yet.')
          else
            ..._leaders.asMap().entries.map((entry) {
              final row = entry.value;
              final name = row['display_name']?.toString().trim().isNotEmpty == true
                  ? row['display_name'].toString()
                  : '@${row['username'] ?? 'player'}';
              final provisional = row['score_is_provisional'] == true;
              return ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(child: Text('${entry.key + 1}')),
                title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(provisional ? 'Provisional score' : 'Verified score'),
                trailing: Text('${row['total_score'] ?? 0}',
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              );
            }),
          const SizedBox(height: 4),
          Text('Challenge scores are provisional until server-side gameplay verification is available.',
            style: Theme.of(context).textTheme.bodySmall),
        ]),
      ),
    );
  }
}
