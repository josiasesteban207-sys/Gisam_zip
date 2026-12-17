import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/gisam_pet_sprite.dart';
import '../../core/services/gisam_economy.dart';

/// Small virtual park with paced wandering and temporary care activities.
class PetParkPage extends StatefulWidget {
  final GisamEconomy economy;
  const PetParkPage({super.key, required this.economy});
  @override
  State<PetParkPage> createState() => _PetParkPageState();
}

class _PetParkPageState extends State<PetParkPage> with WidgetsBindingObserver {
  final _random = math.Random();
  double _x = .18;
  double _y = .35;
  int _food = 3, _clean = 3, _fun = 3;
  int _lastActionRevision = -1;
  bool _tickerEnabled = true;
  String _notice =
      '¡Bienvenido al parque! Tu compañero disfruta de paseos tranquilos.';
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.economy.addListener(_onPetChanged);
    _updateWandering();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      _updateWandering();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tickerEnabled = TickerMode.valuesOf(context).enabled;
    _updateWandering();
  }

  void _updateWandering() {
    final visible = _tickerEnabled &&
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    if (visible && widget.economy.activePet != null) {
      widget.economy.startPetWandering();
    } else {
      widget.economy.stopPetWandering();
    }
  }

  void _onPetChanged() {
    if (!mounted) return;
    _updateWandering();
    final revision = widget.economy.petActionRevision;
    if (widget.economy.petAction == GisamPetAction.walk &&
        revision != _lastActionRevision) {
      _lastActionRevision = revision;
      setState(() {
        _x = .1 + _random.nextDouble() * .66;
        _y = .28 + _random.nextDouble() * .34;
      });
    } else {
      setState(() {});
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.economy.removeListener(_onPetChanged);
    widget.economy.stopPetWandering();
    super.dispose();
  }

  void _care(String type) {
    final action = switch (type) {
      'food' => GisamPetAction.eat,
      'clean' => GisamPetAction.bath,
      'sleep' => GisamPetAction.sleep,
      _ => GisamPetAction.play,
    };
    if (!widget.economy.petState.request(action)) {
      setState(() =>
          _notice = 'Esta acción no tiene una animación disponible todavía.');
      return;
    }
    setState(() {
      switch (type) {
        case 'food':
          _food = (_food + 2).clamp(0, 5);
          _notice = '¡Ñam! Gracias por la comida 😋';
          break;
        case 'clean':
          _clean = (_clean + 2).clamp(0, 5);
          _notice = '¡Ahora estoy limpio y feliz! 🫧';
          break;
        case 'sleep':
          _notice = 'Un momento de descanso. 😴';
          break;
        default:
          _fun = (_fun + 2).clamp(0, 5);
          _notice = '¡Eso estuvo divertido! 🎉';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final pets = GisamEconomy.pets
        .where((p) => p.id == widget.economy.activePet)
        .toList();
    final pet = pets.isEmpty ? null : pets.first;
    final canShowSleep = pet?.supportsAnimation(GisamPetAction.sleep) ?? false;
    return Scaffold(
      appBar: AppBar(title: const Text('🌳 Parque de mascotas')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Container(
          height: 340,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            image: const DecorationImage(
              image: AssetImage(
                'assets/themes/pets/fondos_paisaje/paisaje-1.png',
              ),
              fit: BoxFit.cover,
            ),
            gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: .04),
                  Colors.black.withValues(alpha: .12),
                  Colors.black.withValues(alpha: .24),
                ]),
          ),
          child: Stack(children: [
            const Positioned(
                left: 20,
                top: 18,
                child: Text('☀️', style: TextStyle(fontSize: 36))),
            const Positioned(
                right: 18,
                top: 36,
                child: Text('🌳', style: TextStyle(fontSize: 54))),
            const Positioned(
                left: 22,
                bottom: 28,
                child: Text('🌷 🌼 🌱 🌼', style: TextStyle(fontSize: 24))),
            const Positioned(
                right: 20,
                bottom: 30,
                child: Text('🌿 🌷', style: TextStyle(fontSize: 24))),
            AnimatedAlign(
              duration: widget.economy.petAction == GisamPetAction.walk
                  ? widget.economy.petState.currentDuration
                  : const Duration(milliseconds: 500),
              curve: Curves.easeInOut,
              alignment: Alignment(_x * 2 - 1, _y * 2 - 1),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (pet != null)
                  AnimatedBuilder(
                    animation: widget.economy,
                    builder: (context, _) => GisamPetSprite(
                      pet: pet,
                      size: 104,
                      action: widget.economy.petAction,
                      actionRevision: widget.economy.petActionRevision,
                      onTap: () => widget.economy.showPetAction(
                        GisamPetAction.play,
                      ),
                    ),
                  )
                else
                  const Text('🐱', style: TextStyle(fontSize: 60)),
                Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(14)),
                    child: Text(
                        pet == null
                            ? 'Parque de mascotas'
                            : '${pet.name} · ${pet.personality}',
                        style: TextStyle(
                            color: colors.onSurface,
                            fontWeight: FontWeight.bold,
                            fontSize: 11))),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        Card(
            child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(_notice,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w600)))),
        const SizedBox(height: 8),
        const Text('Actividades del parque',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        const SizedBox(height: 3),
        Text(
          'Los indicadores son temporales para esta visita y no se guardan.',
          style:
              TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _needChip('🍖 Comida en esta visita', _food, colors.primary),
          _needChip('🫧 Aseo en esta visita', _clean, colors.tertiary),
          _needChip('🎾 Juego en esta visita', _fun, colors.secondary),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
              child: FilledButton.tonalIcon(
                  onPressed: () => _care('food'),
                  icon: const Icon(Icons.restaurant),
                  label: const Text('Dar comida'))),
          const SizedBox(width: 8),
          Expanded(
              child: FilledButton.tonalIcon(
                  onPressed: () => _care('clean'),
                  icon: const Icon(Icons.bathtub),
                  label: const Text('Bañar'))),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: () => _care('fun'),
              icon: const Icon(Icons.sports_baseball),
              label: const Text('Jugar'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Tooltip(
              message: canShowSleep
                  ? 'Descansar'
                  : 'Faltan los fotogramas de descanso de la mascota.',
              child: FilledButton.tonalIcon(
                onPressed: canShowSleep ? () => _care('sleep') : null,
                icon: const Icon(Icons.bedtime_outlined),
                label: const Text('Descansar'),
              ),
            ),
          ),
        ]),
        if (pet == null)
          const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Text(
                  'Aún no has adoptado una mascota. Michi está disponible gratis; también puedes conocer a Nube y Pipo desde Mascotas.')),
      ]),
    );
  }

  Widget _needChip(String label, int value, Color color) => Chip(
        avatar: Icon(Icons.favorite, color: color, size: 18),
        label: Text('$label · $value/5'),
      );
}
