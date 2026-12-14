
import 'dart:math';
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

  void _openPractice(BuildContext context) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const GamePage()));
  }

  void _showOnlineInfo(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF172B57),
        title: const Text('PLAY WITH FRIENDS', style: TextStyle(color: gold)),
        content: const Text(
          'Online rooms will be available after the game server is connected. '
          'Practice mode is ready to play offline.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('GOT IT', style: TextStyle(color: gold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1768C5), Color(0xFF123D91), Color(0xFF101F62)],
          ),
        ),
        child: Stack(
          children: [
            const Positioned.fill(child: CustomPaint(painter: _LobbyPatternPainter())),
            SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFF0B2D70),
                            border: Border.all(color: gold, width: 2),
                          ),
                          child: const Icon(Icons.person_rounded, color: Colors.white, size: 25),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('PLAYER', style: TextStyle(color: Colors.white54, fontSize: 9, letterSpacing: 1.5)),
                              Text('Ludo Champion', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0B367E),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: gold, width: 1.5),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.monetization_on_rounded, color: Color(0xFFFFD34E), size: 21),
                              SizedBox(width: 6),
                              Text('1,500', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                              SizedBox(width: 5),
                              Icon(Icons.add_circle, color: gold, size: 18),
                            ],
                          ),
                        ),
                        const SizedBox(width: 9),
                        _roundLobbyIcon(Icons.notifications_none_rounded),
                      ],
                    ),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final compact = constraints.maxHeight < 620;
                        return SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(minHeight: constraints.maxHeight - 26),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                const SizedBox(height: 8),
                                Transform.rotate(
                                  angle: -0.035,
                                  child: Container(
                                    width: compact ? 190 : 236,
                                    height: compact ? 150 : 190,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF071D50),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(color: const Color(0xFFFFC94A), width: 4),
                                      boxShadow: const [
                                        BoxShadow(color: Colors.black45, blurRadius: 24, offset: Offset(0, 12)),
                                      ],
                                    ),
                                    padding: const EdgeInsets.all(9),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: CustomPaint(
                                        painter: BoardPainter(LudoGame()),
                                        child: const SizedBox.expand(),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                const Text(
                                  'LUDO MASTER',
                                  style: TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900, letterSpacing: 3, shadows: [Shadow(color: Colors.black54, blurRadius: 9, offset: Offset(0, 3))]),
                                ),
                                const Text(
                                  'ROLL THE DICE • RULE THE BOARD',
                                  style: TextStyle(color: Color(0xFFFFD96A), fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.7),
                                ),
                                const SizedBox(height: 18),
                                _lobbyModeCard(
                                  icon: Icons.people_alt_rounded,
                                  title: 'PLAY WITH FRIENDS',
                                  subtitle: 'Create a room and invite your friends',
                                  color: const Color(0xFFFFC928),
                                  onTap: () => _showOnlineInfo(context),
                                ),
                                const SizedBox(height: 12),
                                _lobbyModeCard(
                                  icon: Icons.emoji_events_rounded,
                                  title: 'PRACTICE',
                                  subtitle: 'Play classic Ludo on this device',
                                  color: const Color(0xFFFFA52E),
                                  onTap: () => _openPractice(context),
                                ),
                                const SizedBox(height: 12),
                                SizedBox(
                                  width: double.infinity,
                                  height: 52,
                                  child: OutlinedButton.icon(
                                    onPressed: () => _openPractice(context),
                                    icon: const Icon(Icons.casino_rounded),
                                    label: const Text('PLAY GAME', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.8)),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: Colors.white,
                                      side: const BorderSide(color: Colors.white70, width: 1.4),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                const Text('CLASSIC FOUR-PLAYER LUDO', style: TextStyle(color: Colors.white54, fontSize: 9, letterSpacing: 1.8)),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _roundLobbyIcon(IconData icon) => Container(
    width: 38,
    height: 38,
    decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF0B367E), border: Border.all(color: gold, width: 1.5)),
    child: Icon(icon, color: const Color(0xFFFFD34E), size: 21),
  );

  static Widget _lobbyModeCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) => Material(
    color: Colors.transparent,
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Ink(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [color, const Color(0xFFFFE17A)]),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white70, width: 1.5),
          boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 12, offset: Offset(0, 5))],
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: Colors.white.withOpacity(0.28), borderRadius: BorderRadius.circular(13)),
              child: Icon(icon, color: const Color(0xFF633B00), size: 30),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(color: Color(0xFF372000), fontWeight: FontWeight.w900, fontSize: 15, letterSpacing: 0.5)),
                  const SizedBox(height: 3),
                  Text(subtitle, style: const TextStyle(color: Color(0xFF694817), fontSize: 10, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded, color: Color(0xFF633B00), size: 17),
          ],
        ),
      ),
    ),
  );
}

class _LobbyPatternPainter extends CustomPainter {
  const _LobbyPatternPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withOpacity(0.035);
    const step = 42.0;
    for (double y = 0; y < size.height + step; y += step) {
      for (double x = 0; x < size.width + step; x += step) {
        final path = Path()
          ..moveTo(x, y - step / 2)
          ..lineTo(x + step / 2, y)
          ..lineTo(x, y + step / 2)
          ..lineTo(x - step / 2, y)
          ..close();
        canvas.drawPath(path, paint);
      }
    }
    final glow = Paint()
      ..shader = RadialGradient(
        colors: [const Color(0xFF65B5FF).withOpacity(0.20), Colors.transparent],
      ).createShader(Rect.fromCircle(center: Offset(size.width / 2, size.height * 0.34), radius: size.width * 0.8));
    canvas.drawRect(Offset.zero & size, glow);
  }

  @override
  bool shouldRepaint(covariant _LobbyPatternPainter oldDelegate) => false;
}

class GamePage extends StatefulWidget {
  const GamePage({super.key});

  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage> {
  final LudoGame game = LudoGame();
  String message = 'RED: Roll the dice';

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
        message = '${playerNames[player]} rolled $value. Tap a token.';
      }
    });
  }

  void moveToken(int player, int token) {
    if (player != game.turn || !game.rolled) return;
    if (!game.legalMoves.contains(token)) return;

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
  }

  void resetGame() {
    setState(() {
      game.reset();
      message = 'RED: Roll the dice';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF111B2D),
        title: const Text(
          'LUDO MASTER',
          style: TextStyle(color: gold, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            onPressed: resetGame,
            icon: const Icon(Icons.refresh, color: gold),
            tooltip: 'New game',
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 10),
            Text(
              game.finished
                  ? 'GAME FINISHED'
                  : '${playerNames[game.turn]} PLAYER TURN',
              style: const TextStyle(
                color: gold,
                fontWeight: FontWeight.bold,
                fontSize: 18,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 5),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9),
              child: Row(
                children: List.generate(4, (index) {
                  final active = game.turn == index && !game.finished;
                  return Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        color: active
                            ? playerColors[index].withOpacity(0.22)
                            : const Color(0xFF121D2E),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: active ? playerColors[index] : Colors.white12,
                          width: active ? 2 : 1,
                        ),
                        boxShadow: active
                            ? [
                                BoxShadow(
                                  color: playerColors[index].withOpacity(0.16),
                                  blurRadius: 10,
                                )
                              ]
                            : [],
                      ),
                      child: Column(
                        children: [
                          Text(
                            playerNames[index],
                            style: TextStyle(
                              color: playerColors[index],
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.6,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${game.players[index].tokens.where((t) => t.finished).length}/4',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: LudoBoard(
                      game: game,
                      onRoll: rollDice,
                      onTokenTap: moveToken,
                    ),
                  ),
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text(
                'Tap your dice to roll, then tap a legal token.',
                style: TextStyle(color: Colors.white54, fontSize: 11),
              ),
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

        final boardSize = size * 0.76;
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
                              token.progress.toDouble(), cell);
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
              _positionDice(0, size),
              _positionDice(1, size),
              _positionDice(2, size),
              _positionDice(3, size),
            ],
          ),
        );
      },
    );
  }

  Widget _positionDice(int player, double size) {
    final game = widget.game;

    final positions = [
      const [0.015, 0.015, -1.0, -1.0],
      const [-1.0, 0.015, 0.015, -1.0],
      const [-1.0, -1.0, 0.015, 0.015],
      const [0.015, -1.0, -1.0, 0.015],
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
    [0, 0], [0, 9], [9, 9], [9, 0],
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
    [1.0 + lane, 7.0],
    [7.0, 13.0 - lane],
    [13.0 - lane, 7.0],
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

  BoardPainter(
    this.game, {
    this.movingPlayer,
    this.movingToken,
    this.moveFrom = 0,
    this.moveTo = 0,
    this.moveT = 0,
  });

  void cell(
    Canvas canvas,
    double s,
    int r,
    int c,
    Color color,
  ) {
    final rect = Rect.fromLTWH(c * s, r * s, s, s);

    canvas.drawRect(rect, Paint()..color = color);

    canvas.drawRect(
      rect,
      Paint()
        ..color = Colors.black26
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.6,
    );
  }

  void home(
    Canvas canvas,
    double s,
    int row,
    int col,
    Color color,
  ) {
    canvas.drawRect(
      Rect.fromLTWH(col * s, row * s, 6 * s, 6 * s),
      Paint()..color = color,
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          (col + 1) * s,
          (row + 1) * s,
          4 * s,
          4 * s,
        ),
        Radius.circular(s * 0.2),
      ),
      Paint()..color = const Color(0xFFFFFDF7),
    );

    const positions = [
      [2,2],[4,2],[2,4],[4,4],
    ];

    for (final p in positions) {
      final center = Offset(
        (col + p[0] + 0.5) * s,
        (row + p[1] + 0.5) * s,
      );

      canvas.drawCircle(
        center,
        s * 0.37,
        Paint()..color = color,
      );

      canvas.drawCircle(
        center,
        s * 0.25,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 15;

    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF182235),
    );

    home(canvas, s, 0, 0, playerColors[0]);
    home(canvas, s, 0, 9, playerColors[1]);
    home(canvas, s, 9, 9, playerColors[2]);
    home(canvas, s, 9, 0, playerColors[3]);

    for (final p in route) {
      cell(canvas, s, p[0], p[1], const Color(0xFFFFFDF7));
    }

    for (int i = 1; i <= 5; i++) {
      cell(canvas, s, 7, i, playerColors[0]);
      cell(canvas, s, i, 7, playerColors[1]);
      cell(canvas, s, 7, 14 - i, playerColors[2]);
      cell(canvas, s, 14 - i, 7, playerColors[3]);
    }

    for (int p = 0; p < 4; p++) {
      final start = route[offsets[p]];
      cell(canvas, s, start[0], start[1], playerColors[p]);
    }

    for (final index in [8, 21, 34, 47]) {
      final point = route[index];

      final painter = TextPainter(
        text: TextSpan(
          text: '★',
          style: TextStyle(
            color: gold,
            fontSize: s * 0.65,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      painter.paint(
        canvas,
        Offset(
          (point[1] + 0.5) * s - painter.width / 2,
          (point[0] + 0.5) * s - painter.height / 2,
        ),
      );
    }

    final center = Offset(7.5 * s, 7.5 * s);

    final triangles = [
      [Offset(6*s,6*s), Offset(9*s,6*s), playerColors[0]],
      [Offset(9*s,6*s), Offset(9*s,9*s), playerColors[1]],
      [Offset(9*s,9*s), Offset(6*s,9*s), playerColors[2]],
      [Offset(6*s,9*s), Offset(6*s,6*s), playerColors[3]],
    ];

    for (final item in triangles) {
      final a = item[0] as Offset;
      final b = item[1] as Offset;

      final path = Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..lineTo(center.dx, center.dy)
        ..close();

      canvas.drawPath(
        path,
        Paint()..color = item[2] as Color,
      );
    }

    for (int p = 0; p < 4; p++) {
      for (int t = 0; t < 4; t++) {
        final token = game.players[p].tokens[t];

        Offset pos;

        if (p == movingPlayer && t == movingToken) {
          if (moveFrom < 0) {
            pos = Offset.lerp(
              tokenPosition(p, t, -1, s),
              tokenPosition(p, t, 0, s),
              moveT,
            )!;
          } else {
            pos = tokenPosition(
              p,
              t,
              moveFrom + (moveTo - moveFrom) * moveT,
              s,
            );
          }
        } else {
          pos = tokenPosition(p, t, token.progress.toDouble(), s);
        }

        if (!game.finished &&
            p == game.turn &&
            game.legalMoves.contains(t)) {
          canvas.drawCircle(
            pos,
            s * 0.43,
            Paint()
              ..color = gold.withOpacity(0.18)
              ..style = PaintingStyle.fill,
          );
          canvas.drawCircle(
            pos,
            s * 0.43,
            Paint()
              ..color = gold
              ..style = PaintingStyle.stroke
              ..strokeWidth = s * 0.045,
          );
        }

        canvas.drawCircle(
          pos + Offset(0, s * 0.035),
          s * 0.34,
          Paint()..color = Colors.black54,
        );

        canvas.drawCircle(
          pos,
          s * 0.29,
          Paint()..color = playerColors[p],
        );

        canvas.drawCircle(
          pos,
          s * 0.20,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4,
        );

        canvas.drawCircle(
          pos,
          s * 0.08,
          Paint()..color = Colors.white,
        );
      }
    }

    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..color = gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant BoardPainter oldDelegate) => true;
}
