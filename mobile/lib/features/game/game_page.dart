import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/gisam_economy.dart';
import '../../core/gisam_controller.dart';
import '../../core/gisam_pet_sprite.dart';

enum _MiniGame { tetris, puzzle, memory, harvest }

class GamePage extends StatefulWidget {
  final GisamEconomy economy;
  final GisamController? controller;

  const GamePage({super.key, required this.economy, this.controller});

  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage> {
  static const _roundLength = 45;
  static const _progressPerBar = 10;
  static const _rows = 18;
  static const _columns = 10;
  static const _pieceShapes = [
    [
      math.Point<int>(0, 0),
      math.Point<int>(1, 0),
      math.Point<int>(0, 1),
      math.Point<int>(1, 1)
    ],
    [
      math.Point<int>(0, 0),
      math.Point<int>(1, 0),
      math.Point<int>(2, 0),
      math.Point<int>(3, 0)
    ],
    [
      math.Point<int>(1, 0),
      math.Point<int>(0, 1),
      math.Point<int>(1, 1),
      math.Point<int>(2, 1)
    ],
    [
      math.Point<int>(1, 0),
      math.Point<int>(2, 0),
      math.Point<int>(0, 1),
      math.Point<int>(1, 1)
    ],
    [
      math.Point<int>(0, 0),
      math.Point<int>(1, 0),
      math.Point<int>(1, 1),
      math.Point<int>(2, 1)
    ],
    [
      math.Point<int>(0, 0),
      math.Point<int>(0, 1),
      math.Point<int>(1, 1),
      math.Point<int>(2, 1)
    ],
    [
      math.Point<int>(2, 0),
      math.Point<int>(0, 1),
      math.Point<int>(1, 1),
      math.Point<int>(2, 1)
    ],
  ];
  static const _pieceColors = [
    Colors.transparent,
    Color(0xFF69C8D0),
    Color(0xFFF1D36B),
    Color(0xFF9B85D6),
    Color(0xFF75B985),
    Color(0xFFE57C96),
    Color(0xFF668DD1),
    Color(0xFFE79B61),
  ];

  Timer? _roundTimer;
  Timer? _fallTimer;
  _MiniGame _selectedGame = _MiniGame.tetris;
  List<List<int>> _board = [];
  List<int> _puzzle = [];
  List<math.Point<int>> _piece = _pieceShapes.first;
  int _pieceX = 3;
  int _pieceY = 0;
  int _pieceColor = 1;
  int _puzzleSize = 3;
  int _puzzleLevel = 1;
  static const List<String> _memoryFaces = [
    'ðŸŒ¸',
    'ðŸƒ',
    'ðŸ¦‹',
    'ðŸŒ·',
    'ðŸ„',
    'ðŸŒ¼'
  ];
  List<String> _memoryCards = [];
  final Set<int> _memoryMatched = {};
  final List<int> _memoryOpen = [];
  bool _memoryBusy = false;
  int _memoryTurns = 0;
  static const List<String> _harvestCrops = [
    'ðŸ“',
    'ðŸ¥•',
    'ðŸŽ',
    'ðŸŒ½',
    'ðŸ…',
    'ðŸ'
  ];
  List<String> _harvestGrid = [];
  int _harvested = 0;
  String _harvestTarget = '\\u{1F34E}';
  int _harvestCombo = 0;
  int _harvestBestCombo = 0;
  int _secondsRemaining = _roundLength;
  int _score = 0;
  bool _playing = false;
  bool _starting = false;
  bool _savingReward = false;
  bool _gameOver = false;
  int? _lastReward;
  String? _roundId;
  bool _showGameHub = true;
  bool _showCelebration = false;
  final Map<String, int> _bestScores = {};

  static const _gameNames = <_MiniGame, String>{
    _MiniGame.tetris: 'Tetris del JardÃ­n',
    _MiniGame.puzzle: 'Puzzle Floral',
    _MiniGame.memory: 'JardÃ­n de Memoria',
    _MiniGame.harvest: 'Cosecha RÃ¡pida',
  };
  static const _gameDescriptions = <_MiniGame, String>{
    _MiniGame.tetris: 'Completa lÃ­neas y despeja el tablero.',
    _MiniGame.puzzle: 'Ordena las piezas para revelar el jardÃ­n.',
    _MiniGame.memory: 'Encuentra las parejas escondidas.',
    _MiniGame.harvest: 'Recolecta frutas y verduras a buen ritmo.',
  };
  static const _gameIcons = <_MiniGame, IconData>{
    _MiniGame.tetris: Icons.grid_view_rounded,
    _MiniGame.puzzle: Icons.extension_rounded,
    _MiniGame.memory: Icons.filter_vintage_rounded,
    _MiniGame.harvest: Icons.grass_rounded,
  };
  static const _gameColors = <_MiniGame, Color>{
    _MiniGame.tetris: Color(0xFF78B8C8),
    _MiniGame.puzzle: Color(0xFFE6A0B3),
    _MiniGame.memory: Color(0xFF9B86C9),
    _MiniGame.harvest: Color(0xFFE9A9B7),
  };

  int get _filledBars => _score ~/ _progressPerBar;
  int get _barProgress => _score % _progressPerBar;

  @override
  void initState() {
    super.initState();
    _prepareRound();
    _loadBestScores();
  }

  Future<void> _loadBestScores() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      for (final game in _MiniGame.values) {
        _bestScores[game.name] =
            prefs.getInt('gisam_minigame_best_${game.name}') ?? 0;
      }
    });
  }

  Future<void> _saveBestScore(_MiniGame game, int score) async {
    if (score <= (_bestScores[game.name] ?? 0)) return;
    _bestScores[game.name] = score;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('gisam_minigame_best_${game.name}', score);
  }

  @override
  void dispose() {
    _roundTimer?.cancel();
    _fallTimer?.cancel();
    super.dispose();
  }

  void _prepareRound() {
    _score = 0;
    _secondsRemaining = _roundLength;
    _gameOver = false;
    _board = List.generate(
      _rows,
      (_) => List<int>.filled(_columns, 0),
    );
    _puzzleLevel = 1;
    _puzzle = _createPuzzle(_puzzleLevel);
    _memoryCards = [..._memoryFaces, ..._memoryFaces]..shuffle();
    _memoryMatched.clear();
    _memoryOpen.clear();
    _memoryBusy = false;
    _memoryTurns = 0;
    final harvestRandom = math.Random();
    _harvestGrid = List.generate(9,
        (index) => _harvestCrops[harvestRandom.nextInt(_harvestCrops.length)]);
    _harvestTarget = _harvestCrops[harvestRandom.nextInt(_harvestCrops.length)];
    _harvested = 0;
    _harvestCombo = 0;
    _harvestBestCombo = 0;
    _spawnPiece();
  }

  Future<void> _start() async {
    _roundTimer?.cancel();
    _fallTimer?.cancel();
    setState(() => _starting = true);
    try {
      final roundId = await widget.economy.startMiniGame();
      if (!mounted) return;
      setState(() {
        _roundId = roundId;
        _lastReward = null;
        _showCelebration = false;
        _prepareRound();
        _playing = true;
        _starting = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _starting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo iniciar la partida: $error')),
      );
      return;
    }

    _roundTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsRemaining <= 1) {
        timer.cancel();
        unawaited(_finishRound());
      } else if (mounted) {
        setState(() => _secondsRemaining--);
      }
    });
    _fallTimer = Timer.periodic(const Duration(milliseconds: 550), (_) {
      if (_selectedGame == _MiniGame.tetris) _fallPiece();
    });
  }

  Future<void> _finishRound() async {
    if (!mounted) return;
    final roundId = _roundId;
    if (roundId == null) return;
    _fallTimer?.cancel();
    setState(() {
      _secondsRemaining = 0;
      _playing = false;
      _savingReward = true;
    });
    try {
      final reward = await widget.economy.completeMiniGame(
        score: _score,
        roundId: roundId,
      );
      await _saveBestScore(_selectedGame, _score);
      final activityMission = widget.controller?.missions
              .where(
                  (mission) => mission.id == 'activity' && !mission.completed)
              .toList() ??
          const [];
      if (activityMission.isNotEmpty) {
        try {
          await widget.controller!.completeMission('activity');
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _lastReward = reward;
        _showCelebration = true;
        _savingReward = false;
      });
      if (reward > 0) {
        widget.economy.showPetAction(
          GisamPetAction.celebrate,
          priority: GisamPetActionPriority.activity,
        );
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            reward > 0
                ? 'Â¡Buen trabajo! Ganaste $reward monedas.'
                : 'Completa al menos media barra para ganar monedas.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _savingReward = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se guardÃ³ la recompensa: $error')),
      );
    }
  }

  List<int> _createPuzzle(int level) {
    final size = level < 4
        ? 3
        : level < 7
            ? 4
            : 5;
    _puzzleSize = size;
    final tiles = List<int>.generate(size * size, (index) {
      return index == size * size - 1 ? 0 : index + 1;
    });
    var emptyIndex = tiles.length - 1;
    var previousIndex = -1;
    final random = math.Random();
    final shuffleSteps = math.min(size * size, 8 + level * 2);

    for (var step = 0; step < shuffleSteps; step++) {
      final choices = _neighbors(emptyIndex, size)
          .where((index) => index != previousIndex)
          .toList();
      final nextIndex = choices[random.nextInt(choices.length)];
      tiles[emptyIndex] = tiles[nextIndex];
      tiles[nextIndex] = 0;
      previousIndex = emptyIndex;
      emptyIndex = nextIndex;
    }
    return tiles;
  }

  List<int> _neighbors(int index, int size) {
    final row = index ~/ size;
    final column = index % size;
    return [
      if (row > 0) index - size,
      if (row < size - 1) index + size,
      if (column > 0) index - 1,
      if (column < size - 1) index + 1,
    ];
  }

  void _harvestCrop(int index) {
    if (!_playing) return;
    final pickedCrop = _harvestGrid[index];
    final random = math.Random();
    setState(() {
      _harvestGrid[index] = _harvestCrops[random.nextInt(_harvestCrops.length)];
      if (pickedCrop == _harvestTarget) {
        _harvested++;
        _harvestCombo++;
        _harvestBestCombo = math.max(_harvestBestCombo, _harvestCombo);
        final bonus = math.min(_harvestCombo - 1, 3);
        _score = (_score + 2 + bonus).clamp(0, 300).toInt();
        _harvestTarget = _harvestCrops[random.nextInt(_harvestCrops.length)];
      } else {
        _harvestCombo = 0;
      }
    });
  }

  Future<void> _tapMemoryCard(int index) async {
    if (!_playing ||
        _memoryBusy ||
        _memoryMatched.contains(index) ||
        _memoryOpen.contains(index)) {
      return;
    }
    setState(() {
      _memoryOpen.add(index);
      if (_memoryOpen.length == 2) {
        _memoryTurns++;
        _memoryBusy = true;
      }
    });
    if (_memoryOpen.length < 2) {
      return;
    }
    final first = _memoryOpen[0];
    final second = _memoryOpen[1];
    if (_memoryCards[first] == _memoryCards[second]) {
      setState(() {
        _memoryMatched.addAll([first, second]);
        _memoryOpen.clear();
        _memoryBusy = false;
        _score = (_score + 10).clamp(0, 300).toInt();
        if (_memoryMatched.length == _memoryCards.length) {
          _memoryCards = [..._memoryFaces, ..._memoryFaces]..shuffle();
          _memoryMatched.clear();
        }
      });
    } else {
      await Future.delayed(const Duration(milliseconds: 650));
      if (!mounted) return;
      setState(() {
        _memoryOpen.clear();
        _memoryBusy = false;
      });
    }
  }

  void _movePuzzleTile(int index) {
    if (!_playing) return;
    final emptyIndex = _puzzle.indexOf(0);
    final sameRow = index ~/ _puzzleSize == emptyIndex ~/ _puzzleSize &&
        (index - emptyIndex).abs() == 1;
    final sameColumn = index % _puzzleSize == emptyIndex % _puzzleSize &&
        (index - emptyIndex).abs() == _puzzleSize;
    if (!sameRow && !sameColumn) return;

    setState(() {
      _puzzle[emptyIndex] = _puzzle[index];
      _puzzle[index] = 0;
      if (_isPuzzleSolved()) {
        _score = (_score + _progressPerBar).clamp(0, 300).toInt();
        _puzzleLevel++;
        _puzzle = _createPuzzle(_puzzleLevel);
      }
    });
  }

  bool _isPuzzleSolved() {
    for (var index = 0; index < _puzzle.length - 1; index++) {
      if (_puzzle[index] != index + 1) return false;
    }
    return _puzzle.last == 0;
  }

  void _spawnPiece() {
    final random = math.Random();
    _piece = _pieceShapes[random.nextInt(_pieceShapes.length)];
    _pieceColor = 1 + random.nextInt(_pieceColors.length - 1);
    _pieceX = _columns ~/ 2 - 1;
    _pieceY = 0;
  }

  bool _canPlace(int x, int y, List<math.Point<int>> shape) {
    for (final cell in shape) {
      final column = x + cell.x;
      final row = y + cell.y;
      if (column < 0 || column >= _columns || row < 0 || row >= _rows) {
        return false;
      }
      if (_board[row][column] != 0) return false;
    }
    return true;
  }

  void _fallPiece() {
    if (!_playing || _gameOver) return;
    if (_canPlace(_pieceX, _pieceY + 1, _piece)) {
      setState(() => _pieceY++);
    } else {
      setState(_lockPiece);
    }
  }

  void _movePiece(int dx, int dy) {
    if (!_playing || _gameOver) return;
    final nextX = _pieceX + dx;
    final nextY = _pieceY + dy;
    if (_canPlace(nextX, nextY, _piece)) {
      setState(() {
        _pieceX = nextX;
        _pieceY = nextY;
      });
    } else if (dy > 0) {
      setState(_lockPiece);
    }
  }

  void _rotatePiece() {
    if (!_playing || _gameOver) return;
    final rotated =
        _piece.map((cell) => math.Point<int>(-cell.y, cell.x)).toList();
    final minX = rotated.map((cell) => cell.x).reduce(math.min);
    final minY = rotated.map((cell) => cell.y).reduce(math.min);
    final normalized = rotated
        .map((cell) => math.Point<int>(cell.x - minX, cell.y - minY))
        .toList();
    if (_canPlace(_pieceX, _pieceY, normalized)) {
      setState(() => _piece = normalized);
    }
  }

  void _lockPiece() {
    final nextBoard = _board.map((row) => List<int>.of(row)).toList();
    for (final cell in _piece) {
      final column = _pieceX + cell.x;
      final row = _pieceY + cell.y;
      if (row >= 0 && row < _rows && column >= 0 && column < _columns) {
        nextBoard[row][column] = _pieceColor;
      }
    }

    final remainingRows =
        nextBoard.where((row) => row.any((cell) => cell == 0)).toList();
    final clearedRows = _rows - remainingRows.length;
    _board = [
      ...List.generate(
          _rows - remainingRows.length, (_) => List<int>.filled(_columns, 0)),
      ...remainingRows,
    ];
    if (clearedRows > 0) {
      _score = (_score + clearedRows * _progressPerBar).clamp(0, 300).toInt();
    }
    _spawnPiece();
    if (!_canPlace(_pieceX, _pieceY, _piece)) _gameOver = true;
  }

  Color _cellColor(int row, int column, Color emptyColor) {
    final fixedColor = _board[row][column];
    if (fixedColor != 0) return _pieceColors[fixedColor];
    if (_piece.any(
      (cell) => _pieceX + cell.x == column && _pieceY + cell.y == row,
    )) {
      return _pieceColors[_pieceColor];
    }
    return emptyColor;
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: widget.economy,
        builder: (context, _) {
          final colors = Theme.of(context).colorScheme;
          return Scaffold(
            appBar: AppBar(
              title: Text(
                  _showGameHub ? 'Minijuegos' : _gameNames[_selectedGame]!),
              leading: _showGameHub
                  ? null
                  : IconButton(
                      tooltip: 'Volver a minijuegos',
                      onPressed: _playing || _starting || _savingReward
                          ? null
                          : () => setState(() => _showGameHub = true),
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
              actions: [
                Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF0D8),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 7),
                        child: Text('🪙 ${widget.economy.coins}',
                            style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF805A25))),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            body: _showGameHub
                ? _buildGameHub(colors)
                : _buildGameSession(colors),
          );
        },
      );

  Widget _buildGameHub(ColorScheme colors) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFFFE4EC), Color(0xFFE7F1DF), Color(0xFFFFF3D9)],
            ),
            boxShadow: [
              BoxShadow(
                  color: const Color(0xFFE9A9B7).withValues(alpha: .22),
                  blurRadius: 18,
                  offset: const Offset(0, 8))
            ],
          ),
          child: Row(children: [
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                  Text('Un jardín lleno de retos',
                      style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFFD9799D))),
                  SizedBox(height: 6),
                  Text('Juega un ratito, gana moneditas y haz crecer tu mundo.',
                      style: TextStyle(height: 1.35, color: Color(0xFF526B57))),
                ])),
            const SizedBox(width: 8),
            const Text('🐱🌸', style: TextStyle(fontSize: 48)),
          ]),
        ),
        const SizedBox(height: 18),
        Row(children: [
          Expanded(
              child: _hubStat('Juegos disponibles', '4',
                  Icons.sports_esports_rounded, const Color(0xFFE9A9B7))),
          const SizedBox(width: 10),
          Expanded(
              child: _hubStat(
                  'Tu mejor marca',
                  '${_bestScores.values.fold<int>(0, math.max)} pts',
                  Icons.emoji_events_rounded,
                  const Color(0xFFE5BD69))),
        ]),
        const SizedBox(height: 22),
        const Text('Elige tu aventura',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text('Cada partida dura 45 segundos. ¡Diviértete!',
            style: TextStyle(color: colors.onSurfaceVariant)),
        const SizedBox(height: 14),
        GridView.count(
          crossAxisCount: MediaQuery.sizeOf(context).width > 620 ? 3 : 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: .78,
          children: _MiniGame.values.map((game) => _gameHubCard(game)).toList(),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
              color: const Color(0xFFF1F5E9),
              borderRadius: BorderRadius.circular(20)),
          child: const Row(children: [
            Text('🌱', style: TextStyle(fontSize: 28)),
            SizedBox(width: 12),
            Expanded(
                child: Text(
                    'Consejito: prueba todos los juegos. Cada uno entrena una habilidad diferente.',
                    style: TextStyle(color: Color(0xFF45634A), height: 1.3))),
          ]),
        ),
        const SizedBox(height: 18),
        const Text('Muy pronto en el jardín',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: const [
          _ComingSoonChip(
              icon: Icons.directions_run_rounded, label: 'Salto Sakura'),
          _ComingSoonChip(
              icon: Icons.shield_moon_rounded, label: 'Defensa del Jardín'),
          _ComingSoonChip(
              icon: Icons.explore_rounded, label: 'Aventura Botánica'),
        ]),
      ],
    );
  }

  Widget _hubStat(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
          color: color.withValues(alpha: .16),
          borderRadius: BorderRadius.circular(18)),
      child: Row(children: [
        Icon(icon, color: color, size: 25),
        const SizedBox(width: 9),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value,
              style:
                  const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
          Text(label, style: const TextStyle(fontSize: 11), maxLines: 2),
        ])),
      ]),
    );
  }

  Widget _gameHubCard(_MiniGame game) {
    final color = _gameColors[game]!;
    final best = _bestScores[game.name] ?? 0;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      elevation: 2,
      shadowColor: color.withValues(alpha: .25),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => setState(() {
          _selectedGame = game;
          _showGameHub = false;
          _lastReward = null;
        }),
        child: Padding(
          padding: const EdgeInsets.all(13),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
                child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      color.withValues(alpha: .18),
                      color.withValues(alpha: .42)
                    ]),
              ),
              child: Stack(children: [
                Positioned(
                    right: 8,
                    top: 5,
                    child: Icon(Icons.auto_awesome_rounded,
                        color: color.withValues(alpha: .75), size: 19)),
                Center(child: Icon(_gameIcons[game], size: 49, color: color)),
              ]),
            )),
            const SizedBox(height: 11),
            Text(_gameNames[game]!,
                style:
                    const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
            const SizedBox(height: 4),
            Text(_gameDescriptions[game]!,
                style: TextStyle(
                    fontSize: 11,
                    height: 1.25,
                    color: Colors.blueGrey.shade700),
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
            const SizedBox(height: 9),
            Row(children: [
              const Icon(Icons.emoji_events_rounded,
                  size: 15, color: Color(0xFFD5A33E)),
              const SizedBox(width: 4),
              Expanded(
                  child: Text('Récord: $best',
                      style: const TextStyle(
                          fontSize: 11, fontWeight: FontWeight.w700),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis)),
            ]),
            const SizedBox(height: 9),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: BoxDecoration(
                  color: color, borderRadius: BorderRadius.circular(14)),
              child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('Jugar',
                        style: TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w900)),
                    SizedBox(width: 5),
                    Icon(Icons.play_arrow_rounded,
                        color: Colors.white, size: 18),
                  ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _sessionBadge(
      IconData icon, String label, Color background, Color foreground) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 18, color: foreground),
          const SizedBox(width: 7),
          Flexible(
            child: Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: foreground,
                    fontWeight: FontWeight.w900,
                    fontSize: 14)),
          ),
        ],
      ),
    );
  }

  Widget _buildGameSession(ColorScheme colors) {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                _gameColors[_selectedGame]!.withValues(alpha: .22),
                const Color(0xFFFFFCF5),
              ],
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
                color: _gameColors[_selectedGame]!.withValues(alpha: .28)),
          ),
          child: Row(children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .8),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(_gameIcons[_selectedGame],
                  color: _gameColors[_selectedGame], size: 27),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_gameNames[_selectedGame]!,
                      style: const TextStyle(
                          color: Color(0xFFD9799D),
                          fontSize: 16,
                          fontWeight: FontWeight.w900)),
                  const SizedBox(height: 3),
                  Text(_gameDescriptions[_selectedGame]!,
                      style: const TextStyle(
                          color: Color(0xFF684C58), height: 1.3, fontSize: 12)),
                ],
              ),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        Card(
          color: const Color(0xFFFFFEFA),
          elevation: 3,
          shadowColor: _gameColors[_selectedGame]!.withValues(alpha: .16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
            side: BorderSide(
                color: _gameColors[_selectedGame]!.withValues(alpha: .18)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(children: [
              Row(children: [
                Expanded(
                  child: _sessionBadge(
                    Icons.timer_rounded,
                    '$_secondsRemaining s',
                    _secondsRemaining <= 10
                        ? const Color(0xFFFFE3E0)
                        : const Color(0xFFEAF2E5),
                    _secondsRemaining <= 10
                        ? const Color(0xFFB65D55)
                        : const Color(0xFF477A62),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: _sessionBadge(
                    Icons.stars_rounded,
                    '$_score puntos',
                    const Color(0xFFFFF1D6),
                    const Color(0xFF9B7130),
                  ),
                ),
              ]),
              const SizedBox(height: 10),
              ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: LinearProgressIndicator(
                      value: _barProgress / _progressPerBar,
                      minHeight: 11,
                      backgroundColor: const Color(0xFFF4E7EB),
                      color: const Color(0xFFE9A9B7))),
              const SizedBox(height: 7),
              Text(
                  '$_filledBars barras completas · $_barProgress/$_progressPerBar para la siguiente',
                  textAlign: TextAlign.center,
                  style:
                      TextStyle(fontSize: 12, color: colors.onSurfaceVariant)),
              const SizedBox(height: 18),
              if (_selectedGame == _MiniGame.tetris)
                _buildTetris(colors)
              else if (_selectedGame == _MiniGame.puzzle)
                _buildPuzzle(colors)
              else if (_selectedGame == _MiniGame.memory)
                _buildMemory(colors)
              else
                _buildHarvest(colors),
              const SizedBox(height: 18),
              if (!_showCelebration)
                SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFE58FA8),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14)),
                      onPressed: _playing || _starting || _savingReward
                          ? null
                          : _start,
                      icon: Icon(_playing
                          ? Icons.hourglass_top
                          : Icons.play_arrow_rounded),
                      label: Text(_playing
                          ? '¡Sigue jugando!'
                          : _starting
                              ? 'Preparando partida...'
                              : _lastReward == null
                                  ? 'Empezar partida'
                                  : 'Jugar otra vez'),
                    )),
              if (_lastReward != null) ...[
                const SizedBox(height: 12),
                Text(
                  _lastReward! > 0
                      ? '🎉 Ganaste $_lastReward monedas'
                      : '🌱 Ronda terminada. Sigue practicando para conseguir monedas.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontWeight: FontWeight.w900, color: Color(0xFF477A4C)),
                ),
              ],
              if (_showCelebration && !_savingReward) ...[
                const SizedBox(height: 18),
                _buildVictoryCard(),
              ],
              if (_savingReward)
                const Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: LinearProgressIndicator()),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Text('Récord personal: ${_bestScores[_selectedGame.name] ?? 0} puntos',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        const Text(
            'Consejo: cada minijuego tiene su propio reto. La recompensa se calcula y guarda al finalizar la partida.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12)),
      ],
    );
  }

  Widget _buildVictoryCard() {
    final pet = GisamEconomy.pets
        .where(
          (candidate) =>
              candidate.id == widget.economy.activePet &&
              widget.economy.ownedPets.contains(candidate.id),
        )
        .firstOrNull;
    final reward = _lastReward ?? 0;
    final best = _bestScores[_selectedGame.name] ?? 0;
    final isRecord = _score > 0 && _score >= best;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFE5EF), Color(0xFFFFF5DF), Color(0xFFEAF4E5)],
        ),
        borderRadius: BorderRadius.circular(24),
        border:
            Border.all(color: const Color(0xFFE9A9B7).withValues(alpha: .65)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFE9A9B7).withValues(alpha: .18),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.auto_awesome_rounded, color: Color(0xFFD69A43)),
              const SizedBox(width: 8),
              Text(reward > 0 ? '¡Buen trabajo!' : '¡Buen intento!',
                  style: const TextStyle(
                    color: Color(0xFFD9799D),
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                  )),
              const SizedBox(width: 8),
              const Icon(Icons.auto_awesome_rounded, color: Color(0xFFD69A43)),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            reward > 0
                ? 'Tu compañero celebra contigo'
                : '¡Cada intento te ayuda a mejorar!',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF687A63)),
          ),
          const SizedBox(height: 10),
          TweenAnimationBuilder<double>(
            key: ValueKey('victory-${_selectedGame.name}-$_score'),
            tween: Tween(begin: .72, end: 1),
            duration: const Duration(milliseconds: 620),
            curve: Curves.elasticOut,
            builder: (context, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: pet == null
                ? const Text('\u{1F431}\u{1F338}',
                    style: TextStyle(fontSize: 66))
                : GisamPetSprite(
                    pet: pet,
                    size: 92,
                    action: widget.economy.petState.currentAction,
                    actionRevision: widget.economy.petState.revision,
                  ),
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: [
              _victoryPill(Icons.stars_rounded, '$_score puntos'),
              _victoryPill(Icons.monetization_on_rounded, '+$reward monedas'),
              if (isRecord)
                _victoryPill(Icons.emoji_events_rounded, 'Nuevo récord'),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            reward > 0
                ? '¡Lo hiciste genial! Sigue cuidando tu jardín.'
                : 'Sigue practicando. Tu próxima recompensa está más cerca.',
            textAlign: TextAlign.center,
            style: const TextStyle(
                color: Color(0xFF526B57), fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => setState(() {
                    _showGameHub = true;
                    _showCelebration = false;
                  }),
                  icon: const Icon(Icons.home_rounded),
                  label: const Text('Menú'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFE58FA8),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: _start,
                  icon: const Icon(Icons.replay_rounded),
                  label: const Text('Otra vez'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _victoryPill(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .78),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: const Color(0xFF668B6A)),
          const SizedBox(width: 5),
          Text(label,
              style: const TextStyle(
                color: Color(0xFFD9799D),
                fontWeight: FontWeight.w800,
                fontSize: 12,
              )),
        ],
      ),
    );
  }

  Widget _buildHarvest(ColorScheme colors) {
    if (!_playing) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
              colors: [Color(0xFFE7F3D9), Color(0xFFFFF0D9)]),
          borderRadius: BorderRadius.circular(22),
        ),
        child: const Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.grass_rounded, size: 48, color: Color(0xFF477A4C)),
          SizedBox(height: 8),
          Text('¡Cosecha antes de que termine el tiempo!',
              style: TextStyle(fontWeight: FontWeight.w800)),
          Text('Toca los cultivos para recogerlos y sumar puntos.'),
        ]),
      );
    }
    return Column(children: [
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
              colors: [Color(0xFFE8F3E3), Color(0xFFFFF4DF)]),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFB9D3B1)),
        ),
        child: Row(children: [
          const Icon(Icons.ads_click_rounded,
              color: Color(0xFF477A4C), size: 28),
          const SizedBox(width: 10),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                const Text('Busca y recoge',
                    style: TextStyle(
                        fontWeight: FontWeight.w900, color: Color(0xFFD9799D))),
                const SizedBox(height: 3),
                Text('Objetivo: $_harvestTarget',
                    style: const TextStyle(fontSize: 22)),
              ])),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('Racha x$_harvestCombo',
                style: const TextStyle(
                    fontWeight: FontWeight.w900, color: Color(0xFF477A4C))),
            Text('Mejor x$_harvestBestCombo',
                style: TextStyle(fontSize: 11, color: colors.onSurfaceVariant)),
          ]),
        ]),
      ),
      const SizedBox(height: 12),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        const Text('Huerto activo',
            style: TextStyle(fontWeight: FontWeight.w800)),
        Text('Recolectados: $_harvested',
            style: TextStyle(color: colors.onSurfaceVariant)),
      ]),
      const SizedBox(height: 10),
      GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: _harvestGrid.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 9,
            mainAxisSpacing: 9,
            childAspectRatio: 1.15),
        itemBuilder: (context, index) => Material(
          color: const Color(0xFFEAF3E3),
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => _harvestCrop(index),
            child: Center(
                child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              transitionBuilder: (child, animation) =>
                  ScaleTransition(scale: animation, child: child),
              child: Text(_harvestGrid[index],
                  key: ValueKey('crop-$index-${_harvestGrid[index]}'),
                  style: const TextStyle(fontSize: 34)),
            )),
          ),
        ),
      ),
    ]);
  }

  Widget _buildMemory(ColorScheme colors) {
    if (!_playing) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 18),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [
            colors.primaryContainer.withValues(alpha: .85),
            colors.secondaryContainer.withValues(alpha: .65)
          ]),
          borderRadius: BorderRadius.circular(22),
        ),
        child: const Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.filter_vintage_rounded, size: 48),
          SizedBox(height: 8),
          Text('Encuentra las parejas del jardín',
              style: TextStyle(fontWeight: FontWeight.w800)),
          Text('Memoriza las flores y suma 10 puntos por pareja.'),
        ]),
      );
    }
    return Column(children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text('Parejas: ${_memoryMatched.length ~/ 2}/6',
            style: const TextStyle(fontWeight: FontWeight.w800)),
        Text('Intentos: $_memoryTurns',
            style: TextStyle(color: colors.onSurfaceVariant)),
      ]),
      const SizedBox(height: 10),
      GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: _memoryCards.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 9,
            mainAxisSpacing: 9,
            childAspectRatio: 1.12),
        itemBuilder: (context, index) {
          final revealed =
              _memoryOpen.contains(index) || _memoryMatched.contains(index);
          return AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                  colors: revealed
                      ? [const Color(0xFFFFF0F4), const Color(0xFFE8F3E7)]
                      : [colors.primary, colors.tertiary]),
              borderRadius: BorderRadius.circular(17),
              border: Border.all(
                  color: revealed
                      ? const Color(0xFFE9A9B7)
                      : colors.outlineVariant),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withValues(alpha: .07),
                    blurRadius: 7,
                    offset: const Offset(0, 3))
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(17),
                onTap: revealed || _memoryBusy
                    ? null
                    : () => _tapMemoryCard(index),
                child: Center(
                    child: Text(revealed ? _memoryCards[index] : '✿',
                        style: TextStyle(
                            fontSize: revealed ? 31 : 29,
                            color: revealed
                                ? const Color(0xFFD9799D)
                                : Colors.white,
                            fontWeight: FontWeight.w900))),
              ),
            ),
          );
        },
      ),
    ]);
  }

  Widget _buildTetris(ColorScheme colors) {
    if (!_playing) {
      return Container(
        width: 230,
        height: 180,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.primaryContainer.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.grid_view_rounded, size: 54),
            SizedBox(height: 8),
            Text('Completa líneas para llenar la barra'),
          ],
        ),
      );
    }

    final boardWidth = math
        .min(
          280.0,
          MediaQuery.sizeOf(context).width - 88,
        )
        .toDouble();
    return Column(
      children: [
        Center(
          child: SizedBox(
            width: boardWidth,
            child: AspectRatio(
              aspectRatio: _columns / _rows,
              child: GridView.builder(
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _rows * _columns,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: _columns,
                  childAspectRatio: 1,
                ),
                itemBuilder: (context, index) {
                  final row = index ~/ _columns;
                  final column = index % _columns;
                  return Container(
                    margin: const EdgeInsets.all(1),
                    decoration: BoxDecoration(
                      color: _cellColor(
                        row,
                        column,
                        colors.surfaceContainerHighest,
                      ),
                      borderRadius: BorderRadius.circular(3),
                      border: Border.all(
                        color: colors.outlineVariant.withValues(alpha: 0.5),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        if (_gameOver)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('¡Tablero lleno! Tu partida sigue contando.'),
          ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          children: [
            IconButton.filledTonal(
              tooltip: 'Mover izquierda',
              onPressed:
                  _playing && !_gameOver ? () => _movePiece(-1, 0) : null,
              icon: const Icon(Icons.chevron_left),
            ),
            IconButton.filledTonal(
              tooltip: 'Bajar pieza',
              onPressed: _playing && !_gameOver ? () => _movePiece(0, 1) : null,
              icon: const Icon(Icons.keyboard_double_arrow_down),
            ),
            IconButton.filledTonal(
              tooltip: 'Mover derecha',
              onPressed: _playing && !_gameOver ? () => _movePiece(1, 0) : null,
              icon: const Icon(Icons.chevron_right),
            ),
            IconButton.filledTonal(
              tooltip: 'Girar pieza',
              onPressed: _playing && !_gameOver ? _rotatePiece : null,
              icon: const Icon(Icons.rotate_right),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPuzzle(ColorScheme colors) {
    if (!_playing) {
      return Container(
        width: 230,
        height: 180,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.primaryContainer.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.extension_rounded, size: 54),
            SizedBox(height: 8),
            Text('Ordena las piezas y avanza de nivel'),
          ],
        ),
      );
    }

    final boardWidth = math
        .min(
          310.0,
          MediaQuery.sizeOf(context).width - 64,
        )
        .toDouble();
    return Column(
      children: [
        Text(
          'Nivel $_puzzleLevel · $_puzzleSize×$_puzzleSize',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Center(
          child: SizedBox(
            width: boardWidth,
            child: AspectRatio(
              aspectRatio: 1,
              child: GridView.builder(
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _puzzle.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: _puzzleSize,
                ),
                itemBuilder: (context, index) {
                  final tile = _puzzle[index];
                  return Padding(
                    padding: const EdgeInsets.all(3),
                    child: tile == 0
                        ? const SizedBox.expand()
                        : Material(
                            color: colors.primaryContainer,
                            borderRadius: BorderRadius.circular(10),
                            child: InkWell(
                              onTap: () => _movePuzzleTile(index),
                              borderRadius: BorderRadius.circular(10),
                              child: Center(
                                child: Text(
                                  '$tile',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(
                                        fontWeight: FontWeight.bold,
                                        color: colors.onPrimaryContainer,
                                      ),
                                ),
                              ),
                            ),
                          ),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ComingSoonChip extends StatelessWidget {
  final IconData icon;
  final String label;
  const _ComingSoonChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) => Chip(
        avatar: Icon(icon, size: 17, color: const Color(0xFF668B6A)),
        label: Text(label),
        backgroundColor: const Color(0xFFF0F4E9),
        side: BorderSide.none,
        labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11),
      );
}
