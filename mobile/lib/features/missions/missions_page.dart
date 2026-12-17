import 'package:flutter/material.dart';
import '../../core/gisam_controller.dart';
import '../../core/gisam_motion_feedback.dart';

class MissionsPage extends StatelessWidget {
  final GisamController controller;
  const MissionsPage({super.key, required this.controller});

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final items = controller.missions;
          final done = items.where((m) => m.completed).length;
          final ratio = items.isEmpty ? 0.0 : done / items.length;
          return Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(title: const Text('Pequeños pasos')),
            body: RefreshIndicator(
              onRefresh: controller.refreshProfile,
              child: ListView(padding: const EdgeInsets.all(18), children: [
                const Text('Cada misión es una oportunidad para florecer.',
                    style: TextStyle(color: Color(0xFF827A68))),
                const SizedBox(height: 18),
                Container(
                    padding: const EdgeInsets.all(19),
                    decoration: BoxDecoration(
                        color: const Color(0xFFEAF1E5),
                        borderRadius: BorderRadius.circular(25)),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('TU PROGRESO DE HOY',
                              style: TextStyle(
                                  color: Color(0xFFD9799D),
                                  fontWeight: FontWeight.w800,
                                  fontSize: 11)),
                          const SizedBox(height: 12),
                          Text('$done de ${items.length} misiones',
                              style: const TextStyle(
                                  color: Color(0xFFD9799D),
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800)),
                          const SizedBox(height: 13),
                          GisamAnimatedProgress(
                            value: ratio,
                            minHeight: 10,
                            backgroundColor: const Color(0xFFDCE7D5),
                            color: const Color(0xFFE9A9B7),
                            semanticsLabel: 'Progreso de misiones de hoy',
                          ),
                          const SizedBox(height: 9),
                          const Text('Vas avanzando a tu propio ritmo.',
                              style: TextStyle(
                                  color: Color(0xFF788274), fontSize: 12)),
                        ])),
                const SizedBox(height: 23),
                const Text('Tus misiones',
                    style: TextStyle(
                        color: Color(0xFFD9799D),
                        fontSize: 21,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                if (controller.loading && items.isEmpty)
                  const Center(
                      child: Padding(
                          padding: EdgeInsets.all(28),
                          child: CircularProgressIndicator()))
                else if (items.isEmpty)
                  const Text('Aún no tienes misiones disponibles.')
                else
                  ...items.map((m) => AnimatedContainer(
                        duration: MediaQuery.of(context).disableAnimations
                            ? Duration.zero
                            : const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                        margin: const EdgeInsets.only(bottom: 11),
                        padding: const EdgeInsets.all(15),
                        decoration: BoxDecoration(
                            color: m.completed
                                ? const Color(0xFFEAF1E5)
                                : const Color(0xFFFFF9EF),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                                color: m.completed
                                    ? const Color(0xFFD7E7D5)
                                    : const Color(0xFFE8DDCC))),
                        child: Row(children: [
                          CircleAvatar(
                            backgroundColor: m.completed
                                ? const Color(0xFFE9A9B7)
                                : const Color(0xFFF5E3E6),
                            child: AnimatedSwitcher(
                              duration: MediaQuery.of(context).disableAnimations
                                  ? Duration.zero
                                  : const Duration(milliseconds: 220),
                              transitionBuilder: (child, animation) =>
                                  FadeTransition(
                                opacity: animation,
                                child: ScaleTransition(
                                    scale: animation, child: child),
                              ),
                              child: Icon(
                                m.completed
                                    ? Icons.check_rounded
                                    : Icons.circle_outlined,
                                key: ValueKey(m.completed),
                                color: m.completed
                                    ? Colors.white
                                    : const Color(0xFFD69AAA),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Text(m.title,
                                    style: const TextStyle(
                                        color: Color(0xFFD9799D),
                                        fontWeight: FontWeight.w800)),
                                const SizedBox(height: 4),
                                AnimatedSwitcher(
                                  duration:
                                      MediaQuery.of(context).disableAnimations
                                          ? Duration.zero
                                          : const Duration(milliseconds: 220),
                                  child: Text(
                                    m.completed
                                        ? 'Completada · ¡Buen trabajo!'
                                        : 'Completa esta acción dentro de GISAM',
                                    key: ValueKey(m.completed),
                                    style: const TextStyle(
                                        color: Color(0xFF827A68), fontSize: 12),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text('+ ${m.xp} EXP',
                                    style: const TextStyle(
                                        color: Color(0xFF897D75),
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12)),
                              ])),
                          Text(m.completed ? 'Completada' : 'Pendiente',
                              style: TextStyle(
                                  color: m.completed
                                      ? const Color(0xFF56805E)
                                      : const Color(0xFF897D75),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700)),
                        ]),
                      )),
              ]),
            ),
          );
        },
      );
}
