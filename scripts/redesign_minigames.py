from pathlib import Path
p = Path(r'C:\Users\User\Documents\gisi\mobile\lib\features\game\game_page.dart')
s = p.read_text(encoding='utf-8')
original = s

def replace_once(old, new, label):
    global s
    if old not in s:
        raise SystemExit(f'Anchor not found: {label}')
    s = s.replace(old, new, 1)

replace_once('enum _MiniGame { tetris, puzzle }', 'enum _MiniGame { tetris, puzzle, memory }', 'enum')
replace_once('  int _puzzleLevel = 1;\n', '''  int _puzzleLevel = 1;
  static const List<String> _memoryFaces = ['🌸', '🍃', '🦋', '🌷', '🍄', '🌼'];
  List<String> _memoryCards = [];
  final Set<int> _memoryMatched = {};
  final List<int> _memoryOpen = [];
  bool _memoryBusy = false;
  int _memoryTurns = 0;
''', 'memory state')
replace_once('    _puzzle = _createPuzzle(_puzzleLevel);\n    _spawnPiece();', '''    _puzzle = _createPuzzle(_puzzleLevel);
    _memoryCards = [..._memoryFaces, ..._memoryFaces]..shuffle();
    _memoryMatched.clear();
    _memoryOpen.clear();
    _memoryBusy = false;
    _memoryTurns = 0;
    _spawnPiece();''', 'prepare memory')
replace_once('  void _movePuzzleTile(int index) {', '''  Future<void> _tapMemoryCard(int index) async {
    if (!_playing || _memoryBusy || _memoryMatched.contains(index) || _memoryOpen.contains(index)) return;
    setState(() {
      _memoryOpen.add(index);
      if (_memoryOpen.length == 2) {
        _memoryTurns++;
        _memoryBusy = true;
      }
    });
    if (_memoryOpen.length < 2) return;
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

  void _movePuzzleTile(int index) {''', 'memory handler')
replace_once('''                    ButtonSegment(
                      value: _MiniGame.puzzle,
                      icon: Icon(Icons.extension_rounded),
                      label: Text('Puzzle'),
                    ),
''', '''                    ButtonSegment(
                      value: _MiniGame.puzzle,
                      icon: Icon(Icons.extension_rounded),
                      label: Text('Puzzle'),
                    ),
                    ButtonSegment(
                      value: _MiniGame.memory,
                      icon: Icon(Icons.filter_vintage_rounded),
                      label: Text('Memoria'),
                    ),
''', 'memory segment')
replace_once('''                        if (_selectedGame == _MiniGame.tetris)
                          _buildTetris(colors)
                        else
                          _buildPuzzle(colors),''', '''                        if (_selectedGame == _MiniGame.tetris)
                          _buildTetris(colors)
                        else if (_selectedGame == _MiniGame.puzzle)
                          _buildPuzzle(colors)
                        else
                          _buildMemory(colors),''', 'game renderer')
replace_once("'En Tetris, cada línea completa llena una barra. En el '\n                      'puzzle, completa niveles. 5–9 puntos dan 8 monedas; '", "'En Tetris, completa líneas; en Puzzle, ordena las piezas; '\n                      'en Memoria, encuentra parejas de flores. Cada pareja '\n                      'suma 10 puntos. 5–9 puntos dan 8 monedas; '", 'instructions')
insert = '''
  Widget _buildMemory(ColorScheme colors) {
    if (!_playing) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 18),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [colors.primaryContainer.withValues(alpha: .85), colors.secondaryContainer.withValues(alpha: .65)]),
          borderRadius: BorderRadius.circular(22),
        ),
        child: const Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.filter_vintage_rounded, size: 48),
          SizedBox(height: 8),
          Text('Encuentra las parejas del jardín', style: TextStyle(fontWeight: FontWeight.w800)),
          Text('Memoriza las flores y suma 10 puntos por pareja.'),
        ]),
      );
    }
    return Column(children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text('Parejas: ${_memoryMatched.length ~/ 2}/6', style: const TextStyle(fontWeight: FontWeight.w800)),
        Text('Intentos: $_memoryTurns', style: TextStyle(color: colors.onSurfaceVariant)),
      ]),
      const SizedBox(height: 10),
      GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: _memoryCards.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 9, mainAxisSpacing: 9, childAspectRatio: 1.12),
        itemBuilder: (context, index) {
          final revealed = _memoryOpen.contains(index) || _memoryMatched.contains(index);
          return AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: revealed ? [const Color(0xFFFFF0F4), const Color(0xFFE8F3E7)] : [colors.primary, colors.tertiary]),
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: revealed ? const Color(0xFFE9A9B7) : colors.outlineVariant),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .07), blurRadius: 7, offset: const Offset(0, 3))],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(17),
                onTap: revealed || _memoryBusy ? null : () => _tapMemoryCard(index),
                child: Center(child: Text(revealed ? _memoryCards[index] : '✿', style: TextStyle(fontSize: revealed ? 31 : 29, color: revealed ? const Color(0xFF315C46) : Colors.white, fontWeight: FontWeight.w900))),
              ),
            ),
          );
        },
      ),
    ]);
  }

'''
replace_once('  Widget _buildTetris(ColorScheme colors) {', insert + '  Widget _buildTetris(ColorScheme colors) {', 'memory widget')
if s == original:
    raise SystemExit('No changes made')
backup = p.with_suffix('.dart.bak-minigames-20261210')
if not backup.exists():
    backup.write_text(original, encoding='utf-8')
p.write_text(s, encoding='utf-8')
print('Updated GamePage with a new floral memory game and refreshed selection/content. Backup:', backup)
