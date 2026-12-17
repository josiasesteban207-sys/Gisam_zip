from pathlib import Path
p = Path(r'C:\Users\User\Documents\gisi\mobile\lib\features\game\game_page.dart')
s = p.read_text(encoding='utf-8')
def rep(a,b,label):
    global s
    if a not in s: raise SystemExit('Missing anchor: '+label)
    s=s.replace(a,b,1)
rep('enum _MiniGame { tetris, puzzle, memory }','enum _MiniGame { tetris, puzzle, memory, harvest }','enum')
rep('  int _memoryTurns = 0;\n','''  int _memoryTurns = 0;
  static const List<String> _harvestCrops = ['🍓', '🥕', '🍎', '🌽', '🍅', '🍐'];
  List<String> _harvestGrid = [];
  int _harvested = 0;
''','harvest state')
rep('    _memoryTurns = 0;\n    _spawnPiece();','''    _memoryTurns = 0;
    _harvestGrid = List.generate(9, (index) => _harvestCrops[math.Random().nextInt(_harvestCrops.length)]);
    _harvested = 0;
    _spawnPiece();''','harvest prepare')
rep('  Future<void> _tapMemoryCard(int index) async {','''  void _harvestCrop(int index) {
    if (!_playing) return;
    setState(() {
      _harvestGrid[index] = _harvestCrops[math.Random().nextInt(_harvestCrops.length)];
      _harvested++;
      _score = (_score + 2).clamp(0, 300).toInt();
    });
  }

  Future<void> _tapMemoryCard(int index) async {''','harvest handler')
rep('''                    ButtonSegment(
                      value: _MiniGame.memory,
                      icon: Icon(Icons.filter_vintage_rounded),
                      label: Text('Memoria'),
                    ),
''','''                    ButtonSegment(
                      value: _MiniGame.memory,
                      icon: Icon(Icons.filter_vintage_rounded),
                      label: Text('Memoria'),
                    ),
                    ButtonSegment(
                      value: _MiniGame.harvest,
                      icon: Icon(Icons.grass_rounded),
                      label: Text('Cosecha'),
                    ),
''','harvest segment')
rep('''                        else
                          _buildMemory(colors),''','''                        else if (_selectedGame == _MiniGame.memory)
                          _buildMemory(colors)
                        else
                          _buildHarvest(colors),''','harvest renderer')
rep("'en Memoria, encuentra parejas de flores. Cada pareja '\n                      'suma 10 puntos. 5–9 puntos dan 8 monedas; '","'en Memoria, encuentra parejas de flores; en Cosecha, '\n                      'recolecta los cultivos. Cada pareja suma 10 puntos '\n                      'y cada cosecha suma 2. 5–9 puntos dan 8 monedas; '",'harvest help')
insert='''
  Widget _buildHarvest(ColorScheme colors) {
    if (!_playing) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFFE7F3D9), Color(0xFFFFF0D9)]),
          borderRadius: BorderRadius.circular(22),
        ),
        child: const Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.grass_rounded, size: 48, color: Color(0xFF477A4C)),
          SizedBox(height: 8),
          Text('¡Cosecha antes de que termine el tiempo!', style: TextStyle(fontWeight: FontWeight.w800)),
          Text('Toca los cultivos para recogerlos y sumar puntos.'),
        ]),
      );
    }
    return Column(children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        const Text('Huerto activo', style: TextStyle(fontWeight: FontWeight.w800)),
        Text('Recolectados: $_harvested', style: TextStyle(color: colors.onSurfaceVariant)),
      ]),
      const SizedBox(height: 10),
      GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: _harvestGrid.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 9, mainAxisSpacing: 9, childAspectRatio: 1.15),
        itemBuilder: (context, index) => Material(
          color: const Color(0xFFEAF3E3),
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => _harvestCrop(index),
            child: Center(child: Text(_harvestGrid[index], style: const TextStyle(fontSize: 34))),
          ),
        ),
      ),
    ]);
  }

'''
rep('  Widget _buildMemory(ColorScheme colors) {',insert+'  Widget _buildMemory(ColorScheme colors) {','harvest widget')
p.write_text(s,encoding='utf-8')
print('Added Cosecha Rápida. Existing backup remains available.')
