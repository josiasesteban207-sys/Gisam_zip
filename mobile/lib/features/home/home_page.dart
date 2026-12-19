import 'package:flutter/material.dart';
import '../../core/gisam_controller.dart';
import '../../core/gisam_motion_feedback.dart';
import '../../core/theme.dart';
import '../../core/gisam_pet_sprite.dart';
import '../../core/services/gisam_economy.dart';
import '../pets/pets_page.dart';
import '../missions/missions_page.dart';
import 'spirit_tree.dart';
import '../inbox/inbox_page.dart';

class HomePage extends StatefulWidget {
  final GisamController controller;
  final GisamEconomy economy;
  final String? displayName;
  const HomePage(
      {super.key,
      required this.controller,
      required this.economy,
      this.displayName});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  Future<void> _careForTree() async {
    if (!widget.controller.missions
        .any((m) => m.id == 'tree' && !m.completed)) {
      return;
    }
    try {
      await widget.controller.completeMission('tree');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo actualizar tu árbol: $e')),
        );
      }
    }
  }

  void _openMissions() => Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => MissionsPage(controller: widget.controller)));
  void _openPets() => Navigator.push(context,
      MaterialPageRoute(builder: (_) => PetsPage(economy: widget.economy)));

  @override
  Widget build(BuildContext context) {
    final progress = widget.controller.progress;
    final missions = widget.controller.missions;
    final done = missions.where((m) => m.completed).length;
    final completion = missions.isEmpty ? 0.0 : done / missions.length;
    final canCare = missions.any((m) => m.id == 'tree' && !m.completed);
    final pet = GisamEconomy.pets.firstWhere(
        (p) => p.id == widget.economy.activePet,
        orElse: () => GisamEconomy.pets.first);
    final hasPet = widget.economy.activePet != null;
    final treeStage = TreeGrowthStage.forLevel(progress.level);
    final stage = treeStage.index;
    final treeStageProgress = treeStage.progressToNext(
      progress.level,
      progress.xp,
      progress.xpRequired,
    );
    final nextTreeStage =
        treeStage.nextLevel == null ? null : TreeGrowthStage.all[stage + 1];
    final name = widget.displayName?.trim().isNotEmpty == true
        ? widget.displayName!.trim().split(' ').first
        : 'explorador';

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: widget.controller.refreshProfile,
        color: GisamTheme.forest,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 30),
          children: [
            _WelcomeHero(
                name: name,
                level: progress.level,
                xp: progress.xp,
                xpRequired: progress.xpRequired,
                coins: widget.economy.coins,
                onMenu: () => Scaffold.of(context).openDrawer()),
            const SizedBox(height: 12),
            Material(
              color: const Color(0xFFEAF1E8),
              borderRadius: BorderRadius.circular(19),
              child: InkWell(
                borderRadius: BorderRadius.circular(19),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const InboxPage()),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
                  child: Row(children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .8),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.inbox_rounded, color: Color(0xFF315C46)),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Tu bandeja de mensajes', style: TextStyle(color: Color(0xFF315C46), fontWeight: FontWeight.w900, fontSize: 14)),
                        SizedBox(height: 3),
                        Text('Solicitudes de amistad y recordatorios para ti', style: TextStyle(color: Color(0xFF788B78), fontSize: 11)),
                      ],
                    )),
                    const Icon(Icons.chevron_right_rounded, color: Color(0xFF315C46)),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 23),
            const _SectionHeading(
                eyebrow: 'TU ESPACIO PERSONAL',
                title: 'Un jardín que crece contigo',
                trailing: Icon(Icons.spa_rounded,
                    color: Color(0xFFE9A9B7), size: 22)),
            const SizedBox(height: 13),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 17, 16, 16),
              decoration: BoxDecoration(
                  color: const Color(0xFFFFFCF8),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: const Color(0xFFECE3DA)),
                  boxShadow: const [
                    BoxShadow(
                        color: Color(0x0D315C46),
                        blurRadius: 22,
                        offset: Offset(0, 8))
                  ]),
              child: Column(children: [
                Row(children: [
                  const Expanded(
                      child: Text('Tu bonsái espiritual',
                          style: TextStyle(
                              color: Color(0xFF315C46),
                              fontSize: 17,
                              fontWeight: FontWeight.w900))),
                  Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 11, vertical: 7),
                      decoration: BoxDecoration(
                          color: const Color(0xFFF8E8ED),
                          borderRadius: BorderRadius.circular(30)),
                      child: Text(treeStage.name,
                          style: const TextStyle(
                              color: Color(0xFF9B6175),
                              fontSize: 11,
                              fontWeight: FontWeight.w800))),
                ]),
                const SizedBox(height: 14),
                Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                        gradient: const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xFFFFF0F3), Color(0xFFF8F1E9)]),
                        borderRadius: BorderRadius.circular(23)),
                    child: Center(
                        child: SpiritTree(
                            onCare: _careForTree, stageIndex: stage))),
                const SizedBox(height: 16),
                Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                  Expanded(
                    child: Text(
                      nextTreeStage == null
                          ? 'Tu árbol alcanzó su máximo esplendor'
                          : 'Siguiente etapa: ${nextTreeStage.name}',
                      style: const TextStyle(
                        color: Color(0xFF315C46),
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  if (nextTreeStage != null)
                    Text('Nivel ${treeStage.nextLevel}',
                        style: const TextStyle(
                          color: Color(0xFF9B7C69),
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        )),
                ]),
                const SizedBox(height: 5),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    treeStage.description,
                    style: const TextStyle(
                      color: Color(0xFF897D75),
                      fontSize: 11,
                      height: 1.35,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                GisamAnimatedProgress(
                  value: treeStageProgress,
                  minHeight: 9,
                  backgroundColor: const Color(0xFFF0EAE4),
                  color: GisamTheme.forest,
                  semanticsLabel:
                      'Progreso hacia la siguiente etapa del bonsái',
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    nextTreeStage == null
                        ? 'Etapa final desbloqueada'
                        : '${(treeStageProgress * 100).round()}% hacia la evolución',
                    style: const TextStyle(
                      color: Color(0xFF9B7C69),
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _TreeStageTrail(activeIndex: stage),
                const SizedBox(height: 14),
                SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: canCare ? _careForTree : null,
                      icon: const Icon(Icons.water_drop_rounded, size: 18),
                      label: Text(canCare
                          ? 'Dedicar un momento al árbol · +30 EXP'
                          : 'Tu árbol ya recibió sus cuidados'),
                      style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF315C46),
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: const Color(0xFFE8EEE6),
                          disabledForegroundColor: const Color(0xFF71816F),
                          minimumSize: const Size.fromHeight(50),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(17))),
                    )),
              ]),
            ),
            const SizedBox(height: 22),
            const _SectionHeading(
                eyebrow: 'TU BIENESTAR', title: 'Cómo va tu jardín'),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                  child: _WellbeingCard(
                      icon: Icons.favorite_rounded,
                      label: 'Bienestar',
                      value: progress.health,
                      color: const Color(0xFFF8E5EB))),
              const SizedBox(width: 10),
              Expanded(
                  child: _WellbeingCard(
                      icon: Icons.water_drop_rounded,
                      label: 'Agua',
                      value: progress.water,
                      color: const Color(0xFFE4EFF1))),
              const SizedBox(width: 10),
              Expanded(
                  child: _WellbeingCard(
                      icon: Icons.mood_rounded,
                      label: 'Ánimo',
                      value: progress.happiness,
                      color: const Color(0xFFFFF0D9))),
            ]),
            const SizedBox(height: 23),
            _SectionHeading(
                eyebrow: 'AMISTADES DEL JARDÍN',
                title: 'Tus compañeros',
                actionLabel: 'Ver todos',
                onAction: _openPets),
            const SizedBox(height: 12),
            Material(
                color: const Color(0xFFFFFCF8),
                borderRadius: BorderRadius.circular(23),
                child: InkWell(
                  onTap: _openPets,
                  borderRadius: BorderRadius.circular(23),
                  child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(children: [
                        Container(
                            width: 76,
                            height: 76,
                            decoration: BoxDecoration(
                                color: const Color(0xFFEAF1E5),
                                borderRadius: BorderRadius.circular(21)),
                            child: AnimatedBuilder(
                                animation: widget.economy,
                                builder: (_, __) => GisamPetSprite(
                                    pet: pet,
                                    size: 76,
                                    action: widget.economy.petAction,
                                    actionRevision:
                                        widget.economy.petActionRevision))),
                        const SizedBox(width: 14),
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Text(hasPet ? pet.name : 'Conoce a ${pet.name}',
                                  style: const TextStyle(
                                      color: Color(0xFF315C46),
                                      fontWeight: FontWeight.w900,
                                      fontSize: 15)),
                              const SizedBox(height: 4),
                              Text(
                                  hasPet
                                      ? 'Tu compañero también forma parte de tu historia.'
                                      : 'Adopta a tu primer compañero y cuídalo.',
                                  style: const TextStyle(
                                      color: Color(0xFF897D75),
                                      fontSize: 12,
                                      height: 1.35)),
                            ])),
                        const Icon(Icons.arrow_forward_ios_rounded,
                            size: 16, color: Color(0xFFE9A9B7)),
                      ])),
                )),
            const SizedBox(height: 23),
            _SectionHeading(
                eyebrow: 'A TU RITMO',
                title: 'Pequeños pasos',
                actionLabel: 'Ver misiones',
                onAction: _openMissions),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                  color: const Color(0xFFEAF1E8),
                  borderRadius: BorderRadius.circular(23)),
              child: Column(children: [
                Row(children: [
                  Container(
                      width: 43,
                      height: 43,
                      decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: .8),
                          borderRadius: BorderRadius.circular(15)),
                      child: const Icon(Icons.check_rounded,
                          color: Color(0xFF477452), size: 25)),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text('$done de ${missions.length} misiones',
                            style: const TextStyle(
                                color: Color(0xFFD9799D),
                                fontWeight: FontWeight.w900,
                                fontSize: 15)),
                        const SizedBox(height: 3),
                        const Text('Cada pequeño avance cuenta.',
                            style: TextStyle(
                                color: Color(0xFF788B78), fontSize: 11)),
                      ])),
                  Text('${(completion * 100).round()}%',
                      style: const TextStyle(
                          color: Color(0xFFD9799D),
                          fontWeight: FontWeight.w900,
                          fontSize: 18)),
                ]),
                const SizedBox(height: 13),
                GisamAnimatedProgress(
                  value: completion,
                  minHeight: 7,
                  backgroundColor: Colors.white,
                  color: const Color(0xFFE9A9B7),
                  semanticsLabel: 'Misiones completadas',
                ),
              ]),
            ),
            const SizedBox(height: 18),
            Center(
                child: Text('Florecer también es aprender a ir despacio.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: const Color(0xFF987D75).withValues(alpha: .9),
                        fontSize: 11,
                        fontStyle: FontStyle.italic))),
          ],
        ),
      ),
    );
  }
}

class _TreeStageTrail extends StatelessWidget {
  final int activeIndex;
  const _TreeStageTrail({required this.activeIndex});

  static const _labels = ['Semilla', 'Brote', 'Joven', 'Florecido'];
  static const _icons = [
    Icons.grass_rounded,
    Icons.eco_rounded,
    Icons.park_rounded,
    Icons.local_florist_rounded,
  ];

  @override
  Widget build(BuildContext context) => Row(
        children: List.generate(_labels.length, (index) {
          final reached = index <= activeIndex;
          final active = index == activeIndex;
          return Expanded(
            child: Column(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 280),
                  width: active ? 34 : 29,
                  height: active ? 34 : 29,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: reached
                        ? const Color(0xFFD9799D)
                        : const Color(0xFFF0EAE4),
                    border: Border.all(
                      color:
                          active ? const Color(0xFFE5B6C4) : Colors.transparent,
                      width: active ? 2 : 0,
                    ),
                  ),
                  child: Icon(
                    _icons[index],
                    size: active ? 18 : 15,
                    color: reached ? Colors.white : const Color(0xFFB6AA9D),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  _labels[index],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: active
                        ? const Color(0xFFD9799D)
                        : const Color(0xFF9B8D80),
                    fontSize: 9,
                    fontWeight: active ? FontWeight.w900 : FontWeight.w600,
                  ),
                ),
              ],
            ),
          );
        }),
      );
}

class _WelcomeHero extends StatelessWidget {
  final String name;
  final int level, xp, xpRequired, coins;
  final VoidCallback onMenu;
  const _WelcomeHero(
      {required this.name,
      required this.level,
      required this.xp,
      required this.xpRequired,
      required this.coins,
      required this.onMenu});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(19, 17, 19, 19),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF315C46), Color(0xFF244635)]),
          borderRadius: BorderRadius.circular(28),
          boxShadow: const [
            BoxShadow(
                color: Color(0x22315C46), blurRadius: 20, offset: Offset(0, 9))
          ],
        ),
        child: Stack(children: [
          Positioned(
              right: -17,
              top: -28,
              child: Icon(Icons.local_florist_rounded,
                  size: 132, color: Colors.white.withValues(alpha: .07))),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Material(
                  color: Colors.white.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                      onTap: onMenu,
                      borderRadius: BorderRadius.circular(14),
                      child: const SizedBox(
                          width: 42,
                          height: 42,
                          child:
                              Icon(Icons.menu_rounded, color: Colors.white)))),
              const SizedBox(width: 11),
              const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('GISAM',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2)),
                    Text('TU JARDÍN, TU ESPACIO',
                        style: TextStyle(
                            color: Color(0xFFD8E8D8),
                            fontSize: 9,
                            letterSpacing: 1.2,
                            fontWeight: FontWeight.w700)),
                  ]),
              const Spacer(),
              Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                      color: const Color(0xFFFFE7B8),
                      borderRadius: BorderRadius.circular(30)),
                  child: Row(children: [
                    const Icon(Icons.paid_rounded,
                        size: 16, color: Color(0xFF9A7132)),
                    const SizedBox(width: 5),
                    Text('$coins',
                        style: const TextStyle(
                            color: Color(0xFF76562B),
                            fontWeight: FontWeight.w900,
                            fontSize: 12)),
                  ])),
            ]),
            const SizedBox(height: 25),
            Text('Qué alegría verte,',
                style: TextStyle(
                    color: Colors.white.withValues(alpha: .82),
                    fontSize: 13,
                    fontWeight: FontWeight.w500)),
            const SizedBox(height: 2),
            Text('$name 🌸',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 27,
                    height: 1.12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -.4)),
            const SizedBox(height: 15),
            Container(
                padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
                decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(17),
                    border:
                        Border.all(color: Colors.white.withValues(alpha: .12))),
                child: Row(children: [
                  const Icon(Icons.auto_awesome_rounded,
                      color: Color(0xFFFFE7B8), size: 18),
                  const SizedBox(width: 9),
                  Expanded(
                      child: Text('Nivel $level  ·  $xp / $xpRequired EXP',
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 12))),
                  const Icon(Icons.eco_rounded,
                      color: Color(0xFFD4E8D0), size: 18),
                ])),
          ]),
        ]),
      );
}

class _SectionHeading extends StatelessWidget {
  final String eyebrow, title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget? trailing;
  const _SectionHeading(
      {required this.eyebrow,
      required this.title,
      this.actionLabel,
      this.onAction,
      this.trailing});

  @override
  Widget build(BuildContext context) =>
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(eyebrow,
              style: const TextStyle(
                  color: Color(0xFFB07D8F),
                  fontSize: 9,
                  letterSpacing: 1.5,
                  fontWeight: FontWeight.w900)),
          const SizedBox(height: 3),
          Text(title,
              style: const TextStyle(
                  color: Color(0xFF315C46),
                  fontSize: 19,
                  height: 1.2,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -.3)),
        ])),
        if (actionLabel != null)
          GisamPressFeedback(
              child: TextButton(
                  onPressed: onAction,
                  style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFFD9799D),
                      visualDensity: VisualDensity.compact),
                  child: Text(actionLabel!,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 11))))
        else if (trailing != null)
          trailing!,
      ]);
}

class _WellbeingCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final int value;
  final Color color;
  const _WellbeingCard(
      {required this.icon,
      required this.label,
      required this.value,
      required this.color});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(10, 13, 10, 12),
        decoration: BoxDecoration(
            color: color, borderRadius: BorderRadius.circular(20)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: const Color(0xFF315C46), size: 19),
          const SizedBox(height: 10),
          Text('$value%',
              style: const TextStyle(
                  color: Color(0xFF315C46),
                  fontSize: 19,
                  fontWeight: FontWeight.w900)),
          const SizedBox(height: 2),
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: Color(0xFF897D75),
                  fontSize: 10,
                  fontWeight: FontWeight.w700)),
        ]),
      );
}
