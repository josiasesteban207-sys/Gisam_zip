from pathlib import Path
p=Path(r'C:\Users\User\Documents\gisi\mobile\lib\features\game\game_page.dart')
s=p.read_text(encoding='utf-8')

def rep(a,b,label):
    global s
    if a not in s: raise SystemExit('Missing anchor: '+label)
    s=s.replace(a,b,1)

rep("import 'package:flutter/material.dart';", "import 'package:flutter/material.dart';\nimport 'package:shared_preferences/shared_preferences.dart';", 'prefs import')
rep('  String? _roundId;\n', '''  String? _roundId;
  bool _showGameHub = true;
  final Map<String, int> _bestScores = {};

  static const _gameNames = <_MiniGame, String>{
    _MiniGame.tetris: 'Tetris del Jardín',
    _MiniGame.puzzle: 'Puzzle Floral',
    _MiniGame.memory: 'Jardín de Memoria',
    _MiniGame.harvest: 'Cosecha Rápida',
  };
  static const _gameDescriptions = <_MiniGame, String>{
    _MiniGame.tetris: 'Completa líneas y despeja el tablero.',
    _MiniGame.puzzle: 'Ordena las piezas para revelar el jardín.',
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
    _MiniGame.harvest: Color(0xFF82A982),
  };
''','hub state')
rep('    _prepareRound();\n  }\n\n  @override\n  void dispose()', '''    _prepareRound();
    _loadBestScores();
  }

  Future<void> _loadBestScores() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      for (final game in _MiniGame.values) {
        _bestScores[game.name] = prefs.getInt('gisam_minigame_best_${game.name}') ?? 0;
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
  void dispose()''','load records')
rep('''      final activityMission = widget.controller?.missions
''','''      await _saveBestScore(_selectedGame, _score);
      final activityMission = widget.controller?.missions
''','save score')
start=s.index('  @override\n  Widget build(BuildContext context) => AnimatedBuilder(')
end=s.index('  Widget _buildHarvest(ColorScheme colors) {',start)
new='''  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: widget.economy,
        builder: (context, _) {
          final colors = Theme.of(context).colorScheme;
          return Scaffold(
            appBar: AppBar(
              title: Text(_showGameHub ? 'Minijuegos' : _gameNames[_selectedGame]!),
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
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        child: Text('🪙 ${widget.economy.coins}', style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF805A25))),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            body: _showGameHub ? _buildGameHub(colors) : _buildGameSession(colors),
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
            boxShadow: [BoxShadow(color: const Color(0xFFE9A9B7).withValues(alpha: .22), blurRadius: 18, offset: const Offset(0, 8))],
          ),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [
              Text('Un jardín lleno de retos', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900, color: Color(0xFF315C46))),
              SizedBox(height: 6),
              Text('Juega un ratito, gana moneditas y haz crecer tu mundo.', style: TextStyle(height: 1.35, color: Color(0xFF526B57))),
            ])),
            const SizedBox(width: 8),
            const Text('🐱🌸', style: TextStyle(fontSize: 48)),
          ]),
        ),
        const SizedBox(height: 18),
        Row(children: [
          Expanded(child: _hubStat('Juegos disponibles', '4', Icons.sports_esports_rounded, const Color(0xFFE9A9B7))),
          const SizedBox(width: 10),
          Expanded(child: _hubStat('Tu mejor marca', '${_bestScores.values.fold<int>(0, math.max)} pts', Icons.emoji_events_rounded, const Color(0xFFE5BD69))),
        ]),
        const SizedBox(height: 22),
        const Text('Elige tu aventura', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text('Cada partida dura 45 segundos. ¡Diviértete!', style: TextStyle(color: colors.onSurfaceVariant)),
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
          decoration: BoxDecoration(color: const Color(0xFFF1F5E9), borderRadius: BorderRadius.circular(20)),
          child: const Row(children: [
            Text('🌱', style: TextStyle(fontSize: 28)),
            SizedBox(width: 12),
            Expanded(child: Text('Consejito: prueba todos los juegos. Cada uno entrena una habilidad diferente.', style: TextStyle(color: Color(0xFF45634A), height: 1.3))),
          ]),
        ),
        const SizedBox(height: 18),
        const Text('Muy pronto en el jardín', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: const [
          _ComingSoonChip(icon: Icons.directions_run_rounded, label: 'Salto Sakura'),
          _ComingSoonChip(icon: Icons.shield_moon_rounded, label: 'Defensa del Jardín'),
          _ComingSoonChip(icon: Icons.explore_rounded, label: 'Aventura Botánica'),
        ]),
      ],
    );
  }

  Widget _hubStat(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(color: color.withValues(alpha: .16), borderRadius: BorderRadius.circular(18)),
      child: Row(children: [
        Icon(icon, color: color, size: 25),
        const SizedBox(width: 9),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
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
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [color.withValues(alpha: .18), color.withValues(alpha: .42)]),
              ),
              child: Stack(children: [
                Positioned(right: 8, top: 5, child: Icon(Icons.auto_awesome_rounded, color: color.withValues(alpha: .75), size: 19)),
                Center(child: Icon(_gameIcons[game], size: 49, color: color)),
              ]),
            )),
            const SizedBox(height: 11),
            Text(_gameNames[game]!, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14), maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 4),
            Text(_gameDescriptions[game]!, style: TextStyle(fontSize: 11, height: 1.25, color: Colors.blueGrey.shade700), maxLines: 2, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 9),
            Row(children: [
              const Icon(Icons.emoji_events_rounded, size: 15, color: Color(0xFFD5A33E)),
              const SizedBox(width: 4),
              Expanded(child: Text('Récord: $best', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis)),
            ]),
            const SizedBox(height: 9),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(14)),
              child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text('Jugar', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                SizedBox(width: 5),
                Icon(Icons.play_arrow_rounded, color: Colors.white, size: 18),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _buildGameSession(ColorScheme colors) {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          decoration: BoxDecoration(color: const Color(0xFFFFF0F4), borderRadius: BorderRadius.circular(18)),
          child: Row(children: [
            const Text('🌸', style: TextStyle(fontSize: 26)),
            const SizedBox(width: 10),
            Expanded(child: Text(_gameDescriptions[_selectedGame]!, style: const TextStyle(color: Color(0xFF684C58), fontWeight: FontWeight.w600))),
          ]),
        ),
        const SizedBox(height: 14),
        Card(
          elevation: 2,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text('⏱ $_secondsRemaining s', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 19)),
                Text('Puntos: $_score', style: const TextStyle(fontWeight: FontWeight.w800)),
              ]),
              const SizedBox(height: 10),
              ClipRRect(borderRadius: BorderRadius.circular(20), child: LinearProgressIndicator(value: _barProgress / _progressPerBar, minHeight: 11, backgroundColor: const Color(0xFFF4E7EB), color: const Color(0xFF82A982))),
              const SizedBox(height: 7),
              Text('$_filledBars barras completas · $_barProgress/$_progressPerBar para la siguiente', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant)),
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
              SizedBox(width: double.infinity, child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE58FA8), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
                onPressed: _playing || _starting || _savingReward ? null : _start,
                icon: Icon(_playing ? Icons.hourglass_top : Icons.play_arrow_rounded),
                label: Text(_playing ? '¡Sigue jugando!' : _starting ? 'Preparando partida...' : _lastReward == null ? 'Empezar partida' : 'Jugar otra vez'),
              )),
              if (_lastReward != null) ...[
                const SizedBox(height: 12),
                Text('🎉 Ganaste $_lastReward monedas', style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF477A4C))),
              ],
              if (_savingReward) const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator()),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Text('Récord personal: ${_bestScores[_selectedGame.name] ?? 0} puntos', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        const Text('Consejo: cada minijuego tiene su propio reto. La recompensa se calcula y guarda al finalizar la partida.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12)),
      ],
    );
  }

'''
s=s[:start]+new+s[end:]
# append small chip widget after GamePage class
s += '''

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
'''
p.write_text(s,encoding='utf-8')
print('Minigame hub redesigned: cards, responsive grid, persistent local best scores, game session polish, and coming-soon roadmap chips.')
