from pathlib import Path
p = Path(r"C:\Users\User\Documents\gisi\mobile\lib\features\game\game_page.dart")
s = p.read_text(encoding="utf-8-sig")
s = s.replace("import '../../core/gisam_controller.dart';", "import '../../core/gisam_controller.dart';\nimport '../../core/gisam_pet_sprite.dart';")
s = s.replace("  bool _showGameHub = true;\n", "  bool _showGameHub = true;\n  bool _showCelebration = false;\n")
s = s.replace("        _lastReward = null;\n        _prepareRound();", "        _lastReward = null;\n        _showCelebration = false;\n        _prepareRound();")
s = s.replace("      setState(() {\n        _lastReward = reward;\n        _savingReward = false;\n      });", "      setState(() {\n        _lastReward = reward;\n        _showCelebration = true;\n        _savingReward = false;\n      });\n      if (reward > 0) {\n        widget.economy.showPetAction(\n          GisamPetAction.celebrate,\n          priority: GisamPetActionPriority.activity,\n        );\n      }")
needle = "              if (_savingReward) const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator()),"
s = s.replace(needle, "              if (_showCelebration && !_savingReward) ...[\n                const SizedBox(height: 18),\n                _buildVictoryCard(),\n              ],\n" + needle)
marker = "  Widget _buildHarvest(ColorScheme colors) {"
victory = r'''
  Widget _buildVictoryCard() {
    final pet = GisamEconomy.pets.where(
      (candidate) => candidate.id == widget.economy.activePet &&
          widget.economy.ownedPets.contains(candidate.id),
    ).firstOrNull;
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
        border: Border.all(color: const Color(0xFFE9A9B7).withValues(alpha: .65)),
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
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.auto_awesome_rounded, color: Color(0xFFD69A43)),
              SizedBox(width: 8),
              Text('¡Buen trabajo!', style: TextStyle(
                color: Color(0xFF315C46), fontSize: 21,
                fontWeight: FontWeight.w900,
              )),
              SizedBox(width: 8),
              Icon(Icons.auto_awesome_rounded, color: Color(0xFFD69A43)),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            reward > 0 ? 'Tu compañero celebra contigo' : '¡Cada intento te ayuda a mejorar!',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF687A63)),
          ),
          const SizedBox(height: 10),
          TweenAnimationBuilder<double>(
            key: ValueKey('victory-\${_selectedGame.name}-\$_score'),
            tween: Tween(begin: .72, end: 1),
            duration: const Duration(milliseconds: 620),
            curve: Curves.elasticOut,
            builder: (context, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: pet == null
                ? const Text('\u{1F431}\u{1F338}', style: TextStyle(fontSize: 66))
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
              _victoryPill(Icons.stars_rounded, '\$_score puntos'),
              _victoryPill(Icons.monetization_on_rounded, '+\$reward monedas'),
              if (isRecord) _victoryPill(Icons.emoji_events_rounded, 'Nuevo récord'),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            reward > 0
                ? '¡Lo hiciste genial! Sigue cuidando tu jardín.'
                : 'Sigue practicando. Tu próxima recompensa está más cerca.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF526B57), fontWeight: FontWeight.w700),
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
          Text(label, style: const TextStyle(
            color: Color(0xFF315C46), fontWeight: FontWeight.w800, fontSize: 12,
          )),
        ],
      ),
    );
  }

'''
s = s.replace(marker, victory + marker)
p.write_text(s, encoding="utf-8")
print("patched game_page.dart")
