
import 'dart:math';
import 'dart:async';
import 'package:flutter/material.dart';

void main() => runApp(const LudoMaster());

const gold = Color(0xFFD4AF37);
const navy = Color(0xFF080D18);

const playerColors = [
  Color(0xFFE53935),
  Color(0xFF1976D2),
  Color(0xFFFFD600),
  Color(0xFF43A047),
];

const playerNames = ['RED', 'BLUE', 'YELLOW', 'GREEN'];
const offsets = [0, 13, 26, 39];

const route = <List<int>>[
  [6,1],[6,2],[6,3],[6,4],[6,5],
  [5,6],[4,6],[3,6],[2,6],[1,6],
  [0,6],[0,7],[0,8],
  [1,8],[2,8],[3,8],[4,8],[5,8],
  [6,9],[6,10],[6,11],[6,12],[6,13],[6,14],
  [7,14],[8,14],
  [8,13],[8,12],[8,11],[8,10],[8,9],
  [9,8],[10,8],[11,8],[12,8],[13,8],[14,8],
  [14,7],[14,6],
  [13,6],[12,6],[11,6],[10,6],[9,6],
  [8,5],[8,4],[8,3],[8,2],[8,1],[8,0],
  [7,0],[6,0],
];

const safeCells = {0, 8, 13, 21, 26, 34, 39, 47};

// Keep tokens readable when multiple players occupy the same track square.
String stackKeyFor(int player, int progress) {
  if (progress < 0) return 'yard-$player';
  if (progress >= 56) return 'home-$player';
  if (progress <= 50) {
    return 'track-${(offsets[player] + progress) % 52}';
  }
  return 'lane-$player-$progress';
}

Offset stackOffsetFor(int index, int count, double cell) {
  const layouts = <int, List<Offset>>{
    2: [Offset(-0.16, -0.13), Offset(0.16, 0.13)],
    3: [Offset(-0.16, -0.13), Offset(0.16, -0.13), Offset(0, 0.16)],
    4: [Offset(-0.16, -0.16), Offset(0.16, -0.16),
        Offset(-0.16, 0.16), Offset(0.16, 0.16)],
  };
  final points = layouts[count];
  if (points == null || count <= 1) return Offset.zero;
  final point = points[index % points.length];
  return Offset(point.dx * cell, point.dy * cell);
}

Map<String, List<String>> buildTokenStacks(LudoGame game) {
  final groups = <String, List<String>>{};
  for (var p = 0; p < 4; p++) {
    for (var t = 0; t < 4; t++) {
      final progress = game.players[p].tokens[t].progress;
      if (progress < 0 || progress >= 56) continue;
      final key = stackKeyFor(p, progress);
      groups.putIfAbsent(key, () => <String>[]).add('$p-$t');
    }
  }
  return groups;
}

Offset tokenStackOffset(
  Map<String, List<String>> stacks,
  int player,
  int token,
  int progress,
  double cell,
) {
  if (progress < 0 || progress >= 56) return Offset.zero;
  final group = stacks[stackKeyFor(player, progress)] ?? const <String>[];
  final index = group.indexOf('$player-$token');
  return index < 0 ? Offset.zero : stackOffsetFor(index, group.length, cell);
}

class Token {
  int progress;
  Token({this.progress = -1});

  bool get finished => progress == 56;
}

class Player {
  final int id;
  final List<Token> tokens = List.generate(4, (_) => Token());

  Player(this.id);
}

class LudoGame {
  final players = List.generate(4, (i) => Player(i));
  final Random random = Random();

  final List<int> diceValues = [1, 1, 1, 1];

  int turn = 0;
  int? dice;
  int consecutiveSixes = 0;
  bool rolled = false;
  bool finished = false;
  int? winner;

  Player get current => players[turn];

  List<int> get legalMoves {
    if (!rolled || dice == null || finished) return [];
    if (dice == 6 && consecutiveSixes >= 3) return [];

    final result = <int>[];

    for (int i = 0; i < 4; i++) {
      final p = current.tokens[i].progress;

      if (p == -1 && dice == 6) {
        result.add(i);
      } else if (p >= 0 && p < 56 && p + dice! <= 56) {
        result.add(i);
      }
    }

    return result;
  }

  int roll() {
    if (rolled || finished) return dice ?? 1;

    final value = random.nextInt(6) + 1;
    diceValues[turn] = value;

    consecutiveSixes = value == 6 ? consecutiveSixes + 1 : 0;
    dice = value;
    rolled = true;
    return value;
  }

  bool move(int index) {
    if (!rolled || dice == null || finished || index < 0 || index >= 4) {
      return false;
    }
    if (!legalMoves.contains(index)) return false;

    final player = current;
    final token = player.tokens[index];

    if (token.progress == -1) {
      token.progress = 0;
    } else {
      token.progress += dice!;
    }

    final captured = capture(token);
    if (player.tokens.every((t) => t.finished)) {
      finished = true;
      winner = turn;
    }

    final reachedHome = token.progress == 56;
    final extraTurn = dice == 6 || captured || reachedHome;
    if (consecutiveSixes >= 3) consecutiveSixes = 0;

    dice = null;
    rolled = false;

    if (!finished && !extraTurn) {
      nextTurn();
    }

    return captured;
  }

  bool capture(Token token) {
    if (token.progress < 0 || token.progress > 50) return false;

    final cell = (offsets[turn] + token.progress) % 52;

    if (safeCells.contains(cell)) return false;

    bool captured = false;

    for (int p = 0; p < 4; p++) {
      if (p == turn) continue;

      for (final enemy in players[p].tokens) {
        if (enemy.progress < 0 || enemy.progress > 50) continue;

        final enemyCell = (offsets[p] + enemy.progress) % 52;

        if (enemyCell == cell) {
          enemy.progress = -1;
          captured = true;
        }
      }
    }

    return captured;
  }

  void passTurn() {
    if (!rolled || dice == null || finished) return;

    final thirdSixPenalty = dice == 6 && consecutiveSixes >= 3;
    final extraTurn = dice == 6 && !thirdSixPenalty;
    dice = null;
    rolled = false;
    if (thirdSixPenalty) {
      consecutiveSixes = 0;
      nextTurn();
    } else if (!extraTurn) {
      nextTurn();
    }
  }

  void nextTurn() {
    turn = (turn + 1) % 4;
  }

  void reset() {
    for (final player in players) {
      for (final token in player.tokens) {
        token.progress = -1;
      }
    }

    diceValues.fillRange(0, 4, 1);

    turn = 0;
    dice = null;
    consecutiveSixes = 0;
    rolled = false;
    finished = false;
    winner = null;
  }
}

class LudoMaster extends StatelessWidget {
  const LudoMaster({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LUDO MASTER',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: navy,
        colorScheme: const ColorScheme.dark(
          primary: gold,
          secondary: gold,
        ),
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF164A9B), Color(0xFF102E70), Color(0xFF091B49)],
          ),
        ),
        child: Stack(
          children: [
            const Positioned.fill(child: CustomPaint(painter: _LobbyPatternPainter())),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 14, 22, 20),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 46, height: 46,
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(.12),
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(color: Colors.white24),
                          ),
                          child: const Icon(Icons.casino_rounded, color: gold, size: 29),
                        ),
                        const SizedBox(width: 11),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('LUDO MASTER', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1.5, fontSize: 17)),
                              Text('CLASSIC BOARD • 4 PLAYERS', style: TextStyle(color: Colors.white60, fontSize: 9, letterSpacing: 1.2)),
                            ],
                          ),
                        ),
                        _LobbyIconButton(icon: Icons.help_outline_rounded, onTap: () {
                          showDialog<void>(context: context, builder: (_) => AlertDialog(
                            backgroundColor: const Color(0xFF172C5B),
                            title: const Text('How to play', style: TextStyle(color: gold)),
                            content: const Text('Roll a six to bring a token out of base. Move all four tokens to the center to win. Safe squares protect tokens from capture.', style: TextStyle(color: Colors.white)),
                            actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('GOT IT'))],
                          ));
                        }),
                      ],
                    ),
                    const Spacer(),
                    Container(
                      width: 176, height: 176,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const RadialGradient(colors: [Color(0x66FFD76A), Color(0x001B4C9A)]),
                        boxShadow: [BoxShadow(color: gold.withOpacity(.15), blurRadius: 40, spreadRadius: 8)],
                      ),
                      child: const Center(child: Icon(Icons.casino_rounded, color: Color(0xFFFFE6A0), size: 112)),
                    ),
                    const SizedBox(height: 12),
                    const Text('LUDO', style: TextStyle(color: Colors.white, fontSize: 47, fontWeight: FontWeight.w900, letterSpacing: 8, height: 1)),
                    const Text('MASTER', style: TextStyle(color: gold, fontSize: 27, fontWeight: FontWeight.w900, letterSpacing: 7)),
                    const SizedBox(height: 12),
                    const Text('ROLL THE DICE. RULE THE BOARD.', textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70, fontSize: 10, letterSpacing: 2.1, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 30),
                    _LobbyModeCard(
                      icon: Icons.people_alt_rounded,
                      title: 'PLAY WITH FRIENDS',
                      subtitle: 'Local pass-and-play for up to 4 players',
                      accent: const Color(0xFFFFD66B),
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GamePage())),
                    ),
                    const SizedBox(height: 14),
                    _LobbyModeCard(
                      icon: Icons.emoji_events_rounded,
                      title: 'PRACTICE',
                      subtitle: 'Learn the classic Ludo rules',
                      accent: const Color(0xFF73D7FF),
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GamePage(practiceMode: true))),
                    ),
                    const Spacer(),
                    const Text('NO CASH GAMES • JUST CLASSIC LUDO', style: TextStyle(color: Colors.white38, fontSize: 9, letterSpacing: 1.5, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LobbyIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _LobbyIconButton({required this.icon, required this.onTap});
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(30),
    child: Container(
      width: 42, height: 42,
      decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF09265C), border: Border.all(color: gold, width: 2)),
      child: Icon(icon, color: gold),
    ),
  );
}

class _LobbyModeCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final VoidCallback onTap;
  const _LobbyModeCard({required this.icon, required this.title, required this.subtitle, required this.accent, required this.onTap});
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Ink(
        padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 17),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(colors: [Color(0xFF2866BD), Color(0xFF123D86)]),
          border: Border.all(color: accent.withOpacity(.8), width: 1.5),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(.25), blurRadius: 13, offset: const Offset(0, 6))],
        ),
        child: Row(children: [
          Container(width: 58, height: 58, decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(colors: [accent, accent.withOpacity(.65)]),
          ), child: Icon(icon, color: const Color(0xFF17356B), size: 34)),
          const SizedBox(width: 15),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900, letterSpacing: .8)),
            const SizedBox(height: 5),
            Text(subtitle, style: const TextStyle(color: Colors.white70, fontSize: 10)),
          ])),
          const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 28),
        ]),
      ),
    ),
  );
}

class _LobbyPatternPainter extends CustomPainter {
  const _LobbyPatternPainter();
  @override
  void paint(Canvas canvas, Size size) {
    const step = 74.0;
    for (double y = -step; y < size.height + step; y += step) {
      for (double x = -step; x < size.width + step; x += step) {
        final shade = ((x / step).floor() + (y / step).floor()).isEven;
        final paint = Paint()..color = (shade ? const Color(0xFF79B9FF) : const Color(0xFF061F59)).withOpacity(.10);
        final a = Path()..moveTo(x, y)..lineTo(x + step, y)..lineTo(x, y + step)..close();
        final b = Path()..moveTo(x + step, y)..lineTo(x + step, y + step)..lineTo(x, y + step)..close();
        canvas.drawPath(a, paint);
        canvas.drawPath(b, Paint()..color = (shade ? const Color(0xFF061F59) : const Color(0xFF79B9FF)).withOpacity(.075));
      }
    }
  }
  @override
  bool shouldRepaint(covariant _LobbyPatternPainter oldDelegate) => false;
}

class GamePage extends StatefulWidget {
  final bool practiceMode;
  const GamePage({super.key, this.practiceMode = false});
  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage> {
  final LudoGame game = LudoGame();
  String message = 'RED: Roll the dice';
  bool botTurnScheduled = false;
  int? rollingDicePlayer;

  void setDiceRolling(int player, bool rolling) {
    if (!mounted) return;
    setState(() => rollingDicePlayer = rolling ? player : null);
  }

  bool get isBotTurn => widget.practiceMode && game.turn != 0 && !game.finished;

  void scheduleBotTurn() {
    if (!isBotTurn || botTurnScheduled || !mounted) return;
    botTurnScheduled = true;
    Future.delayed(const Duration(milliseconds: 650), () {
      botTurnScheduled = false;
      if (!mounted || !isBotTurn) return;
      final bot = game.turn;
      final value = game.roll();
      if (game.legalMoves.isEmpty) {
        game.passTurn();
        setState(() { message = value == 6 && game.consecutiveSixes == 0
          ? '${playerNames[bot]} lost the turn after three sixes.'
          : '${playerNames[bot]} has no move.'; });
        scheduleBotTurn();
        return;
      }
      final moves = List<int>.from(game.legalMoves);
      moves.sort((a, b) => botMoveScore(bot, b).compareTo(botMoveScore(bot, a)));
      final chosen = moves.first;
      final captured = game.move(chosen);
      setState(() {
        message = game.finished ? '${playerNames[game.winner!]} WINS!' :
          captured ? '${playerNames[bot]} captured a token!' :
          game.turn == bot ? '${playerNames[bot]} gets another turn.' :
          'YOUR TURN: Roll the dice';
      });
      scheduleBotTurn();
    });
  }

  int botMoveScore(int player, int tokenIndex) {
    final token = game.players[player].tokens[tokenIndex];
    final old = token.progress;
    final next = old == -1 ? 0 : old + (game.dice ?? 0);
    var score = next * 2;
    if (old == -1) score += 25;
    if (next == 56) score += 1000;
    if (next >= 0 && next <= 50) {
      final cell = (offsets[player] + next) % 52;
      if (!safeCells.contains(cell)) {
        for (var p = 0; p < 4; p++) {
          if (p == player) continue;
          for (final enemy in game.players[p].tokens) {
            if (enemy.progress >= 0 && enemy.progress <= 50 &&
                (offsets[p] + enemy.progress) % 52 == cell) score += 80;
          }
        }
      }
    }
    return score;
  }

  void rollDice() {
    if (game.finished || game.rolled) return;
    final player = game.turn;
    final value = game.roll();
    setState(() {
      if (game.legalMoves.isEmpty) {
        final thirdSix = value == 6 && game.consecutiveSixes >= 3;
        message = thirdSix
            ? '${playerNames[player]} rolled the third six. Turn forfeited.'
            : '${playerNames[player]} rolled $value. No legal move.';
        game.passTurn();
        message += game.turn == player
            ? ' ${playerNames[player]} gets another turn.'
            : ' ${playerNames[game.turn]} plays.';
      } else {
        message = '${playerNames[player]} rolled $value. Choose a highlighted token.';
      }
    });
    scheduleBotTurn();
  }

  void moveToken(int player, int token) {
    if (player != game.turn || !game.rolled || !game.legalMoves.contains(token)) return;
    final name = playerNames[player];
    final captured = game.move(token);
    setState(() {
      if (game.finished) {
        message = '${playerNames[game.winner!]} WINS!';
      } else if (captured) {
        message = '$name captured an opponent!';
      } else if (game.turn == player) {
        message = '$name gets another turn!';
      } else {
        message = '${playerNames[game.turn]}: Roll the dice';
      }
    });
    scheduleBotTurn();
  }

  void resetGame() {
    setState(() { game.reset(); botTurnScheduled = false; message = 'RED: Roll the dice'; });
  }

  Widget playerCard(int index) {
    final active = game.turn == index && !game.finished;
    final completed = game.players[index].tokens.where((t) => t.finished).length;
    final reverse = index == 2 || index == 1;
    final avatar = Container(
      width: 54,
      height: 43,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [Color.lerp(playerColors[index], Colors.white, .72)!, Color.lerp(playerColors[index], Colors.white, .25)!],
        ),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4, offset: Offset(0, 2))],
      ),
      child: Center(child: Text(playerNames[index][0],
        style: TextStyle(color: playerColors[index], fontSize: 23, fontWeight: FontWeight.w900))),
    );
    final dice = DiceWidget(
      player: index,
      value: game.diceValues[index],
      enabled: active && !game.rolled && rollingDicePlayer == null,
      hideFace: rollingDicePlayer != null && rollingDicePlayer != index,
      onRollingChanged: (rolling) => setDiceRolling(index, rolling),
      onRoll: rollDice,
      size: 45,
    );
    return Expanded(
      child: Container(
        height: 76,
        margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2868B8), Color(0xFF123A7D)]),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: active ? const Color(0xFFFFD34E) : const Color(0xFF537AB8), width: active ? 2 : 1),
          boxShadow: active ? [BoxShadow(color: gold.withOpacity(.28), blurRadius: 8)] : [],
        ),
        child: Column(
          children: [
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: reverse ? [dice, avatar] : [avatar, dice],
              ),
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                Expanded(child: Text(
                  widget.practiceMode && index > 0 ? '${playerNames[index]} CPU' : (index == 0 ? 'You' : 'Player ${index + 1}'),
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  textAlign: reverse ? TextAlign.right : TextAlign.left,
                  style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700),
                )),
                const SizedBox(width: 4),
                ...List.generate(4, (i) => Container(
                  width: 5, height: 5, margin: const EdgeInsets.only(left: 2),
                  decoration: BoxDecoration(shape: BoxShape.circle,
                    color: i < completed ? playerColors[index] : const Color(0xFF66758E)),
                )),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A1D45),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1760B7),
        foregroundColor: Colors.white,
        elevation: 2,
        leading: PopupMenuButton<String>(
          icon: const Icon(Icons.menu_rounded, color: Colors.white, size: 27),
          onSelected: (value) {
            if (value == 'reset') resetGame();
            if (value == 'home') Navigator.pop(context);
          },
          itemBuilder: (context) => const [
            PopupMenuItem(value: 'reset', child: Text('New game')),
            PopupMenuItem(value: 'home', child: Text('Back to lobby')),
          ],
        ),
        centerTitle: true,
        title: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFF0C397D),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFFFD45B), width: 1.2),
          ),
          child: const Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.monetization_on_rounded, color: Color(0xFFFFD45B), size: 19),
            SizedBox(width: 6),
            Text('1,250', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 14)),
          ]),
        ),
        actions: [
          IconButton(
            tooltip: 'Help',
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => AlertDialog(
                backgroundColor: const Color(0xFF172C5B),
                title: const Text('How to play', style: TextStyle(color: gold)),
                content: const Text(
                  'Roll a six to bring a token out of base. Move all four tokens to the center to win. Safe squares protect tokens from capture.',
                  style: TextStyle(color: Colors.white),
                ),
                actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('GOT IT'))],
              ),
            ),
            icon: const Icon(Icons.help_outline_rounded, color: Colors.white, size: 25),
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [Color(0xFF1A4E9B), Color(0xFF102B64), Color(0xFF081A40)]),
        ),
        child: Stack(
          children: [
            const Positioned.fill(child: CustomPaint(painter: _LobbyPatternPainter())),
            SafeArea(
          child: Column(children: [
            const SizedBox(height: 5),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 7), child: Row(children: [playerCard(0), playerCard(3)])),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Container(
                width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(color: Colors.black.withOpacity(.18), borderRadius: BorderRadius.circular(12)),
                child: Text(game.finished ? 'GAME FINISHED' : message, textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
              ),
            ),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  child: AspectRatio(aspectRatio: 1, child: LudoBoard(game: game, onRoll: rollDice, onTokenTap: moveToken)),
                ),
              ),
            ),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 7), child: Row(children: [playerCard(1), playerCard(2)])),
            const Padding(
              padding: EdgeInsets.only(top: 5, bottom: 8),
              child: Text('ROLL YOUR DICE  •  TAP A GLOWING TOKEN TO MOVE', style: TextStyle(color: Colors.white54, fontSize: 8, letterSpacing: 1.1, fontWeight: FontWeight.w700)),
            ),
          ]),
            ),
          ],
        ),
      ),
    );
  }
}

class LudoBoard extends StatefulWidget {
  final LudoGame game;
  final VoidCallback onRoll;
  final void Function(int player, int token) onTokenTap;

  const LudoBoard({
    super.key,
    required this.game,
    required this.onRoll,
    required this.onTokenTap,
  });

  @override
  State<LudoBoard> createState() => _LudoBoardState();
}

class _LudoBoardState extends State<LudoBoard>
    with SingleTickerProviderStateMixin {
  late final AnimationController moveController;

  int? movingPlayer;
  int? movingToken;
  double moveFrom = 0;
  double moveTo = 0;

  bool get isMoving => movingToken != null;
  int? rollingDicePlayer;

  void setDiceRolling(int player, bool rolling) {
    if (!mounted) return;
    setState(() => rollingDicePlayer = rolling ? player : null);
  }

  @override
  void initState() {
    super.initState();

    moveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );

    moveController.addListener(() {
      if (mounted) setState(() {});
    });

    moveController.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        setState(() {
          movingPlayer = null;
          movingToken = null;
        });
      }
    });
  }

  @override
  void dispose() {
    moveController.dispose();
    super.dispose();
  }

  void startMove(int player, int token, int from, int to) {
    final steps = from == -1 ? 1 : (to - from).abs();

    moveController.duration = Duration(
      milliseconds: (steps * 145).clamp(250, 1100).toInt(),
    );

    setState(() {
      movingPlayer = player;
      movingToken = token;
      moveFrom = from.toDouble();
      moveTo = to.toDouble();
    });

    moveController.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = min(constraints.maxWidth, constraints.maxHeight);
        final game = widget.game;

        final boardSize = size * 0.97;
        final boardInset = (size - boardSize) / 2;

        return SizedBox(
          width: size,
          height: size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: boardInset,
                top: boardInset,
                width: boardSize,
                height: boardSize,
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: gold, width: 3),
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: const [
                      BoxShadow(color: Colors.black54, blurRadius: 15,
                          offset: Offset(0, 5)),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(7),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (details) {
                        if (isMoving) return;
                        final cell = boardSize / 15;
                        final point = details.localPosition;
                        final playerIndex = game.turn;
                        double nearest = cell * 0.48;
                        int? selected;
                        for (final t in game.legalMoves) {
                          final token = game.players[playerIndex].tokens[t];
                          final center = tokenPosition(playerIndex, t,
                              token.progress.toDouble(), cell) +
                              tokenStackOffset(buildTokenStacks(game), playerIndex,
                                  t, token.progress, cell);
                          final distance = (point - center).distance;
                          if (distance < nearest) {
                            nearest = distance;
                            selected = t;
                          }
                        }
                        if (selected == null) return;
                        final oldProgress =
                            game.players[playerIndex].tokens[selected].progress;
                        widget.onTokenTap(playerIndex, selected);
                        final newProgress =
                            game.players[playerIndex].tokens[selected].progress;
                        if (newProgress != oldProgress) {
                          startMove(playerIndex, selected, oldProgress, newProgress);
                        }
                      },
                      child: CustomPaint(
                        painter: BoardPainter(
                          game,
                          movingPlayer: movingPlayer,
                          movingToken: movingToken,
                          moveFrom: moveFrom,
                          moveTo: moveTo,
                          moveT: Curves.easeInOut.transform(moveController.value),
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _positionDice(int player, double size) {
    final game = widget.game;

    final positions = [
      const [0.015, 0.015, -1.0, -1.0], // Red top-left
      const [0.015, -1.0, -1.0, 0.015], // Blue bottom-left
      const [-1.0, -1.0, 0.015, 0.015], // Yellow bottom-right
      const [-1.0, 0.015, 0.015, -1.0], // Green top-right
    ];
    final p = positions[player];
    final active = game.turn == player && !game.finished;

    return Positioned(
      left: p[0] >= 0 ? size * p[0] : null,
      top: p[1] >= 0 ? size * p[1] : null,
      right: p[2] >= 0 ? size * p[2] : null,
      bottom: p[3] >= 0 ? size * p[3] : null,
      child: DiceWidget(
        player: player,
        value: game.diceValues[player],
        enabled: active && !game.rolled && !isMoving && rollingDicePlayer == null,
        hideFace: rollingDicePlayer != null && rollingDicePlayer != player,
        onRollingChanged: (rolling) => setDiceRolling(player, rolling),
        onRoll: widget.onRoll,
        size: size * 0.105,
      ),
    );
  }
}

class DiceWidget extends StatefulWidget {
  final int player;
  final int value;
  final bool enabled;
  final VoidCallback onRoll;
  final ValueChanged<bool> onRollingChanged;
  final bool hideFace;
  final double size;

  const DiceWidget({
    super.key,
    required this.player,
    required this.value,
    required this.enabled,
    required this.onRoll,
    required this.onRollingChanged,
    required this.hideFace,
    required this.size,
  });

  @override
  State<DiceWidget> createState() => _DiceWidgetState();
}

class _DiceWidgetState extends State<DiceWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller;
  bool rolling = false;

  @override
  void initState() {
    super.initState();

    controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> handleRoll() async {
    if (!widget.enabled || rolling) return;

    setState(() => rolling = true);
    widget.onRollingChanged(true);
    try {
      await controller.forward(from: 0);
    } on TickerCanceled {
      return;
    }
    if (!mounted) return;
    widget.onRoll();
    widget.onRollingChanged(false);
    if (mounted) setState(() => rolling = false);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: handleRoll,
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, child) {
          final face = rolling
              ? 1 + ((controller.value * 18).floor() % 6)
              : widget.value;

          final angle = rolling
              ? sin(controller.value * pi * 12) *
                  (1 - controller.value) *
                  0.18
              : 0.0;

          final scale = rolling
              ? 1 + sin(controller.value * pi) * 0.08
              : 1.0;

          return Transform.rotate(
            angle: angle,
            child: Transform.scale(
              scale: scale,
              child: Container(
                width: widget.size,
                height: widget.size,
                padding: EdgeInsets.all(widget.size * 0.08),
                decoration: BoxDecoration(
                  color: const Color(0xFF101827),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: widget.enabled ? gold : playerColors[widget.player],
                    width: widget.enabled ? 2.5 : 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.45),
                      blurRadius: 6,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: widget.hideFace
                    ? const SizedBox.expand()
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          FittedBox(
                            child: Text(
                              playerNames[widget.player],
                              style: TextStyle(
                                color: playerColors[widget.player],
                                fontWeight: FontWeight.bold,
                                fontSize: 10,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Center(child: DiceFace(value: face)),
                          ),
                        ],
                      ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class DiceFace extends StatelessWidget {
  final int value;

  const DiceFace({super.key, required this.value});

  static const spots = <int, List<Alignment>>{
    1: [Alignment.center],
    2: [Alignment(-0.55, -0.55), Alignment(0.55, 0.55)],
    3: [
      Alignment(-0.55, -0.55),
      Alignment.center,
      Alignment(0.55, 0.55),
    ],
    4: [
      Alignment(-0.55, -0.55),
      Alignment(0.55, -0.55),
      Alignment(-0.55, 0.55),
      Alignment(0.55, 0.55),
    ],
    5: [
      Alignment(-0.55, -0.55),
      Alignment(0.55, -0.55),
      Alignment.center,
      Alignment(-0.55, 0.55),
      Alignment(0.55, 0.55),
    ],
    6: [
      Alignment(-0.55, -0.55),
      Alignment(0.55, -0.55),
      Alignment(-0.55, 0),
      Alignment(0.55, 0),
      Alignment(-0.55, 0.55),
      Alignment(0.55, 0.55),
    ],
  };

  @override
  Widget build(BuildContext context) {
    final dots = spots[value.clamp(1, 6)]!;

    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFFFFEF8),
          borderRadius: BorderRadius.circular(7),
          boxShadow: const [
            BoxShadow(color: Colors.black26, blurRadius: 2),
          ],
        ),
        child: Stack(
          children: [
            for (final spot in dots)
              Align(
                alignment: spot,
                child: FractionallySizedBox(
                  widthFactor: 0.19,
                  heightFactor: 0.19,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: const Color(0xFF111827),
                      borderRadius: BorderRadius.circular(50),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Offset tokenPosition(
  int player,
  int token,
  double progress,
  double cell,
) {
  const bases = [
    [0, 0], [9, 0], [9, 9], [0, 9],
  ];

  const homes = [
    [2, 2], [4, 2], [2, 4], [4, 4],
  ];

  if (progress < 0) {
    return Offset(
      (bases[player][1] + homes[token][0] + 0.5) * cell,
      (bases[player][0] + homes[token][1] + 0.5) * cell,
    );
  }

  if (progress >= 56) {
    const shifts = [
      Offset(-0.22, -0.22),
      Offset(0.22, -0.22),
      Offset(-0.22, 0.22),
      Offset(0.22, 0.22),
    ];

    return Offset(
      (7.5 + shifts[token].dx) * cell,
      (7.5 + shifts[token].dy) * cell,
    );
  }

  if (progress <= 50) {
    final index = (offsets[player] + progress.floor()) % 52;
    final next = (index + 1) % 52;
    final fraction = progress - progress.floor();

    return Offset(
      (route[index][1] + 0.5 +
              (route[next][1] - route[index][1]) * fraction) *
          cell,
      (route[index][0] + 0.5 +
              (route[next][0] - route[index][0]) * fraction) *
          cell,
    );
  }

  final lane = (progress - 51).clamp(0, 5).toDouble();

  final lanes = [
    [7.0, 1.0 + lane],
    [13.0 - lane, 7.0],
    [7.0, 13.0 - lane],
    [1.0 + lane, 7.0],
  ];

  return Offset(
    (lanes[player][1] + 0.5) * cell,
    (lanes[player][0] + 0.5) * cell,
  );
}

class BoardPainter extends CustomPainter {
  final LudoGame game;
  final int? movingPlayer;
  final int? movingToken;
  final double moveFrom;
  final double moveTo;
  final double moveT;

  BoardPainter(this.game, {
    this.movingPlayer, this.movingToken,
    this.moveFrom = 0, this.moveTo = 0, this.moveT = 0,
  });

  void drawCell(Canvas canvas, double s, int row, int col, Color fill) {
    final rect = Rect.fromLTWH(col*s, row*s, s, s);
    canvas.drawRect(rect, Paint()..color = fill);
    canvas.drawRect(rect.deflate(s*0.025), Paint()
      ..color = const Color(0xFF151515)
      ..style = PaintingStyle.stroke..strokeWidth = s*0.055);
  }

  void drawHome(Canvas canvas, double s, int row, int col, Color color) {
    final base = Rect.fromLTWH(col*s, row*s, 6*s, 6*s);
    canvas.drawRect(base, Paint()..color = color);
    canvas.drawRect(base.deflate(s*0.045), Paint()
      ..color = const Color(0xFF101010)..style = PaintingStyle.stroke..strokeWidth = s*0.07);
    final pad = Rect.fromLTWH((col+.72)*s, (row+.72)*s, 4.56*s, 4.56*s);
    canvas.drawRRect(RRect.fromRectAndRadius(pad, Radius.circular(s*.34)),
      Paint()..color = const Color(0xFFFFFFFF));
    canvas.drawRRect(RRect.fromRectAndRadius(pad, Radius.circular(s*.34)),
      Paint()..color = const Color(0xFF111111)..style = PaintingStyle.stroke..strokeWidth = s*.07);
    final slots = [
      Offset((col+2)*s, (row+2)*s), Offset((col+4)*s, (row+2)*s),
      Offset((col+2)*s, (row+4)*s), Offset((col+4)*s, (row+4)*s),
    ];
    for (final p in slots) {
      canvas.drawCircle(p, s*.48, Paint()..color = const Color(0xFFE9EDF2));
      canvas.drawCircle(p, s*.39, Paint()..color = color);
      canvas.drawCircle(p, s*.39, Paint()..color = const Color(0xFF151515)..style = PaintingStyle.stroke..strokeWidth = s*.035);
    }
  }

  void drawStartArrow(Canvas canvas, double s, int row, int col, int direction) {
    final c = Offset((col + .5) * s, (row + .5) * s);
    final path = Path();
    if (direction == 0) {
      path.moveTo(c.dx - s*.18, c.dy - s*.27);
      path.lineTo(c.dx + s*.22, c.dy);
      path.lineTo(c.dx - s*.18, c.dy + s*.27);
    } else if (direction == 1) {
      path.moveTo(c.dx - s*.27, c.dy - s*.18);
      path.lineTo(c.dx, c.dy + s*.22);
      path.lineTo(c.dx + s*.27, c.dy - s*.18);
    } else if (direction == 2) {
      path.moveTo(c.dx + s*.18, c.dy - s*.27);
      path.lineTo(c.dx - s*.22, c.dy);
      path.lineTo(c.dx + s*.18, c.dy + s*.27);
    } else {
      path.moveTo(c.dx - s*.27, c.dy + s*.18);
      path.lineTo(c.dx, c.dy - s*.22);
      path.lineTo(c.dx + s*.27, c.dy + s*.18);
    }
    path.close();
    canvas.drawPath(path, Paint()..color = Colors.white.withOpacity(.92));
    canvas.drawPath(path, Paint()
      ..color = const Color(0xFF182235)
      ..style = PaintingStyle.stroke..strokeWidth = s*.035);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 15;
    final stacks = buildTokenStacks(game);
    final bounds = Offset.zero & size;
    final outer = RRect.fromRectAndRadius(bounds, Radius.circular(s*.48));
    canvas.drawRRect(outer, Paint()..color = const Color(0xFFFF8733));
    canvas.drawRRect(outer.deflate(s*.18), Paint()..color = const Color(0xFFFFFDF7));
    canvas.drawRRect(outer.deflate(s*.30), Paint()
      ..color = const Color(0xFF151515)..style = PaintingStyle.stroke..strokeWidth = s*.045);

    drawHome(canvas,s,0,0,playerColors[0]);
    drawHome(canvas,s,0,9,playerColors[3]);
    drawHome(canvas,s,9,0,playerColors[1]);
    drawHome(canvas,s,9,9,playerColors[2]);

    for (final p in route) {
      drawCell(canvas,s,p[0],p[1],const Color(0xFFFFFFFF));
    }
    for (var i=1;i<=5;i++) {
      drawCell(canvas,s,7,i,playerColors[0]);
      drawCell(canvas,s,14-i,7,playerColors[1]);
      drawCell(canvas,s,7,14-i,playerColors[2]);
      drawCell(canvas,s,i,7,playerColors[3]);
    }

    const startDirections = [0, 1, 2, 3];
    for (var p=0;p<4;p++) {
      final start=route[offsets[p]];
      drawCell(canvas,s,start[0],start[1],playerColors[p]);
      drawStartArrow(canvas,s,start[0],start[1],startDirections[p]);
    }
    const starIndexes=[8,21,34,47];
    for (final index in starIndexes) {
      final point=route[index];
      final tp=TextPainter(text: TextSpan(text:'☆',style:TextStyle(
        color:const Color(0xFF151515),fontSize:s*.72,fontWeight:FontWeight.w900)),
        textDirection:TextDirection.ltr)..layout();
      tp.paint(canvas,Offset((point[1]+.5)*s-tp.width/2,(point[0]+.5)*s-tp.height/2));
    }

    final center=Offset(7.5*s,7.5*s);
    final triangles=[
      [Offset(6*s,6*s),Offset(9*s,6*s),playerColors[3]],
      [Offset(9*s,6*s),Offset(9*s,9*s),playerColors[2]],
      [Offset(9*s,9*s),Offset(6*s,9*s),playerColors[1]],
      [Offset(6*s,9*s),Offset(6*s,6*s),playerColors[0]],
    ];
    for(final t in triangles) {
      final path=Path()..moveTo((t[0] as Offset).dx,(t[0] as Offset).dy)
        ..lineTo((t[1] as Offset).dx,(t[1] as Offset).dy)
        ..lineTo(center.dx,center.dy)..close();
      canvas.drawPath(path,Paint()..color=t[2] as Color);
      canvas.drawPath(path,Paint()..color=Colors.black..style=PaintingStyle.stroke..strokeWidth=s*.045);
    }
    canvas.drawRect(Rect.fromLTWH(6*s,6*s,3*s,3*s),Paint()
      ..color=Colors.black..style=PaintingStyle.stroke..strokeWidth=s*.06);

    for(var p=0;p<4;p++) {
      for(var t=0;t<4;t++) {
        final token=game.players[p].tokens[t];
        Offset pos;
        if(p==movingPlayer && t==movingToken) {
          pos=tokenPosition(p,t,moveFrom+(moveTo-moveFrom)*moveT,s);
        } else {
          pos=tokenPosition(p,t,token.progress.toDouble(),s);
        }
        final shown=p==movingPlayer && t==movingToken
          ? (moveFrom+(moveTo-moveFrom)*moveT).round() : token.progress;
        pos+=tokenStackOffset(stacks,p,t,shown,s);
        if(!game.finished && p==game.turn && game.legalMoves.contains(t)) {
          canvas.drawCircle(pos,s*.47,Paint()..color=gold.withOpacity(.25));
          canvas.drawCircle(pos,s*.47,Paint()..color=gold..style=PaintingStyle.stroke..strokeWidth=s*.05);
        }
        final tokenPath=Path()
          ..moveTo(pos.dx,pos.dy+s*.38)
          ..cubicTo(pos.dx-s*.34,pos.dy+s*.13,pos.dx-s*.31,pos.dy-s*.22,pos.dx,pos.dy-s*.34)
          ..cubicTo(pos.dx+s*.31,pos.dy-s*.22,pos.dx+s*.34,pos.dy+s*.13,pos.dx,pos.dy+s*.38)..close();
        canvas.drawShadow(tokenPath,Colors.black54,s*.08,true);
        canvas.drawPath(tokenPath,Paint()..color=const Color(0xFFF5F7FA));
        final inner=Path()
          ..moveTo(pos.dx,pos.dy+s*.29)
          ..cubicTo(pos.dx-s*.26,pos.dy+s*.09,pos.dx-s*.23,pos.dy-s*.17,pos.dx,pos.dy-s*.26)
          ..cubicTo(pos.dx+s*.23,pos.dy-s*.17,pos.dx+s*.26,pos.dy+s*.09,pos.dx,pos.dy+s*.29)..close();
        canvas.drawPath(inner,Paint()..shader=RadialGradient(
          center:const Alignment(-.35,-.45),
          colors:[Color.lerp(playerColors[p],Colors.white,.55)!,playerColors[p],
            Color.lerp(playerColors[p],Colors.black,.25)!],
        ).createShader(Rect.fromCircle(center:pos,radius:s*.34)));
        canvas.drawCircle(pos+Offset(0,-s*.14),s*.07,Paint()..color=Colors.white);
      }
    }
    canvas.drawRRect(outer,Paint()..color=const Color(0xFFFF8733)
      ..style=PaintingStyle.stroke..strokeWidth=s*.13);
  }

  @override
  bool shouldRepaint(covariant BoardPainter oldDelegate) => true;
}
