import 'package:flutter/material.dart';

import '../../core/gisam_pet_sprite.dart';
import '../../core/gisam_sakura_rive.dart';
import '../../core/theme.dart';
import '../../core/services/gisam_economy.dart';

class PetsPage extends StatefulWidget {
  final GisamEconomy economy;
  const PetsPage({super.key, required this.economy});

  @override
  State<PetsPage> createState() => _PetsPageState();
}

class _PetsPageState extends State<PetsPage> {
  bool _busy = false;

  Future<void> _adopt(GisamPetOption pet) async {
    setState(() => _busy = true);
    try {
      final success = await widget.economy.adoptPet(pet);
      if (!mounted) return;
      if (success) widget.economy.showPetAction(GisamPetAction.celebrate);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(success
                ? '${pet.name} ya es parte de tu familia.'
                : 'Te faltan monedas. Gana más jugando.')),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo guardar la mascota: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _care(String action) async {
    setState(() => _busy = true);
    try {
      await widget.economy.careForPet(action);
      if (mounted) {
        final message = action == 'feed'
            ? 'Michi ha comido. ¡Gracias por cuidarlo!'
            : action == 'play'
                ? '¡Qué divertido! Tu mascota está más feliz.'
                : '¡Mascota aseada!';
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(error.toString().replaceFirst('Bad state: ', ''))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _hidePet() async {
    try {
      await widget.economy.selectPet(null);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo guardar el cambio: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: widget.economy,
        builder: (context, _) {
          final activePet = GisamEconomy.pets.firstWhere(
            (pet) => pet.id == widget.economy.activePet,
            orElse: () => GisamEconomy.pets.first,
          );
          final hasActivePet = widget.economy.activePet != null;
          return Scaffold(
            backgroundColor: const Color(0xFFFFF8F2),
            body: SafeArea(
              top: false,
              bottom: false,
              child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
              children: [
                Container(
                  padding: const EdgeInsets.all(19),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [GisamTheme.forest, GisamTheme.sage]),
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF244635).withValues(alpha: .12),
                        blurRadius: 22,
                        offset: const Offset(0, 9),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Un amigo para cada momento',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 21,
                                    fontWeight: FontWeight.w900)),
                            SizedBox(height: 7),
                            Text(
                                'Adopta, juega y comparte pequeños momentos en tu jardín.',
                                style: TextStyle(
                                    color: Color(0xFFEAF1E5), height: 1.35)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: .16),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: .22),
                          ),
                        ),
                        child: const Icon(Icons.pets_rounded,
                            size: 31, color: Color(0xFFEAF1E5)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                      color: const Color(0xFFFFFCF8),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: const Color(0xFFE3EAE0)),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF315C46).withValues(alpha: .045),
                          blurRadius: 16,
                          offset: const Offset(0, 5),
                        ),
                      ]),
                  child: Row(children: [
                    const Icon(Icons.local_florist_rounded,
                        color: Color(0xFF56805E), size: 30),
                    const SizedBox(width: 10),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text('Racha: ${widget.economy.loginStreak} días',
                              style: const TextStyle(
                                  color: Color(0xFFD9799D),
                                  fontWeight: FontWeight.w800)),
                          Text(
                              widget.economy.dailyRewardAvailable
                                  ? 'Reclama ${widget.economy.dailyRewardAmount} monedas de hoy'
                                  : 'Recompensa diaria recibida. ¡Vuelve mañana!',
                              style: const TextStyle(
                                  color: Color(0xFF6E806F), fontSize: 11)),
                        ])),
                    FilledButton.tonal(
                        onPressed: widget.economy.dailyRewardAvailable
                            ? () async {
                                final messenger = ScaffoldMessenger.of(context);
                                try {
                                  final reward =
                                      await widget.economy.claimDailyReward();
                                  if (mounted) {
                                    messenger.showSnackBar(SnackBar(
                                        content:
                                            Text('¡Ganaste $reward monedas!')));
                                  }
                                } catch (error) {
                                  if (mounted) {
                                    messenger.showSnackBar(SnackBar(
                                        content: Text(
                                            'No se pudo reclamar: $error')));
                                  }
                                }
                              }
                            : null,
                        child: const Text('Reclamar')),
                  ]),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 17),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFEAF1E5), Color(0xFFFFF0F3)],
                    ),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: const Color(0xFFDCE8D8)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text('Tu compañero actual',
                                style: TextStyle(
                                    color: Color(0xFFD9799D),
                                    fontWeight: FontWeight.w800,
                                    fontSize: 17)),
                          ),
                          _CoinBadge(coins: widget.economy.coins),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: 224,
                        height: 210,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: .82),
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: .9),
                          ),
                        ),
                        alignment: Alignment.center,
                        child: activePet.id == 'snake'
                            ? GisamSakuraRive(
                                pet: activePet,
                                size: 190,
                                action: widget.economy.petAction,
                                actionRevision:
                                    widget.economy.petActionRevision,
                                onTap: () => widget.economy
                                    .showPetAction(GisamPetAction.play),
                              )
                            : GisamPetSprite(
                                pet: activePet,
                                size: 190,
                                action: widget.economy.petAction,
                                actionRevision:
                                    widget.economy.petActionRevision,
                                onTap: () => widget.economy
                                    .showPetAction(GisamPetAction.play),
                              ),
                      ),
                      const SizedBox(height: 12),
                      Text(activePet.name,
                          style: const TextStyle(
                              color: Color(0xFFD9799D),
                              fontSize: 23,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text(activePet.personality,
                          style: const TextStyle(color: Color(0xFF897D75))),
                      const SizedBox(height: 12),
                      _PetNeedBar(
                          label: 'Hambre',
                          value: widget.economy.petHunger,
                          icon: Icons.restaurant_rounded),
                      const SizedBox(height: 7),
                      _PetNeedBar(
                          label: 'Cariño',
                          value: widget.economy.petAffection,
                          icon: Icons.favorite_rounded),
                      const SizedBox(height: 9),
                      Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            OutlinedButton.icon(
                                onPressed: _busy ? null : () => _care('feed'),
                                icon: const Icon(Icons.restaurant, size: 17),
                                label: const Text('Alimentar · 5 🪙')),
                            OutlinedButton.icon(
                                onPressed: _busy ? null : () => _care('play'),
                                icon:
                                    const Icon(Icons.sports_esports, size: 17),
                                label: const Text('Jugar')),
                            OutlinedButton.icon(
                                onPressed: _busy ? null : () => _care('bath'),
                                icon: const Icon(Icons.shower, size: 17),
                                label: const Text('Asear')),
                          ]),
                      const SizedBox(height: 9),
                      Text(
                        hasActivePet
                            ? 'Tócame para jugar y compartir un momento.'
                            : 'Elige una compañera. Michi está disponible gratis.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Color(0xFF6E806F)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Conoce a tus amigos',
                              style: TextStyle(
                                  color: Color(0xFF315C46),
                                  fontSize: 21,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -.35)),
                          SizedBox(height: 3),
                          Text('Cada compañero tiene su propia personalidad.',
                              style: TextStyle(
                                  color: Color(0xFF897D75), fontSize: 12)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEAF1E5),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${widget.economy.ownedPets.length} / ${GisamEconomy.pets.length}',
                        style: const TextStyle(
                          color: Color(0xFF315C46),
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 13),
                ...GisamEconomy.pets.map((pet) {
                  final owned = widget.economy.ownedPets.contains(pet.id);
                  final selected = widget.economy.activePet == pet.id;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFCF8),
                      borderRadius: BorderRadius.circular(25),
                      border: Border.all(
                          color: selected
                              ? const Color(0xFFE9A9B7)
                              : const Color(0xFFE3EAE0),
                          width: selected ? 1.8 : 1),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF315C46).withValues(alpha: .045),
                          blurRadius: 13,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Semantics(
                          image: true,
                          label: 'Ilustración de ${pet.name}',
                          child: Container(
                            width: 78,
                            height: 78,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Color(0xFFF0F5ED),
                                  Color(0xFFE8F0E5),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(21),
                            ),
                            alignment: Alignment.center,
                            child: GisamPetSprite(pet: pet, size: 74),
                          ),
                        ),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(pet.name,
                                  style: const TextStyle(
                                      color: Color(0xFF315C46),
                                      fontWeight: FontWeight.w900,
                                      fontSize: 16)),
                              const SizedBox(height: 4),
                              Text(
                                  selected
                                      ? 'Tu compañero activo'
                                      : owned
                                          ? 'Ya forma parte de tu jardín'
                                          : pet.price == 0
                                              ? 'Primera adopción gratis'
                                              : '${pet.price} monedas',
                                  style: const TextStyle(
                                      color: Color(0xFF788779), fontSize: 12)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        FilledButton.tonal(
                          onPressed:
                              _busy || selected ? null : () => _adopt(pet),
                          style: FilledButton.styleFrom(
                            backgroundColor: selected
                                ? const Color(0xFFF7E8EC)
                                : const Color(0xFFDCE9D8),
                            foregroundColor: const Color(0xFFB96583),
                            minimumSize: const Size(78, 50),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                          child: Text(selected
                              ? 'Activa'
                              : owned
                                  ? 'Elegir'
                                  : 'Adoptar'),
                        ),
                      ],
                    ),
                  );
                }),
                if (widget.economy.activePet != null)
                  TextButton.icon(
                    onPressed: _busy ? null : _hidePet,
                    icon: const Icon(Icons.visibility_off_outlined),
                    label: const Text('Ocultar mascota en Inicio'),
                  ),
                const SizedBox(height: 8),
                Text('Monedas disponibles: ${widget.economy.coins} 🪙',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: Color(0xFF897D75), fontWeight: FontWeight.w700)),
              ],
              ),
            ),
          );
        },
      );
}

class _PetNeedBar extends StatelessWidget {
  final String label;
  final int value;
  final IconData icon;
  const _PetNeedBar(
      {required this.label, required this.value, required this.icon});

  @override
  Widget build(BuildContext context) => Row(children: [
        SizedBox(
            width: 76,
            child: Row(children: [
              Icon(icon, size: 14, color: const Color(0xFF668F65)),
              const SizedBox(width: 4),
              Text(label,
                  style:
                      const TextStyle(fontSize: 11, color: Color(0xFF6E806F)))
            ])),
        Expanded(
            child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                    value: value / 100,
                    minHeight: 8,
                    backgroundColor: const Color(0xFFE9E0D1),
                    color: const Color(0xFFE9A9B7)))),
        const SizedBox(width: 8),
        Text('$value%',
            style: const TextStyle(
                fontSize: 10,
                color: Color(0xFFD9799D),
                fontWeight: FontWeight.w700)),
      ]);
}

class _CoinBadge extends StatelessWidget {
  final int coins;
  const _CoinBadge({required this.coins});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFFFEBCB),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text('$coins 🪙',
            style: const TextStyle(
                color: Color(0xFF765A37), fontWeight: FontWeight.w800)),
      );
}
