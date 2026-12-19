import 'package:flutter/material.dart';
import '../../core/theme.dart';

/// Bandeja visual inicial. Las solicitudes reales se conectarán al backend
/// cuando exista el flujo persistente de solicitudes/aceptación.
class InboxPage extends StatelessWidget {
  const InboxPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Bandeja de mensajes'),
        foregroundColor: GisamTheme.forest,
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: GisamTheme.creamSurface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: GisamTheme.warmBorder),
            ),
            child: const Row(children: [
              Icon(Icons.person_add_alt_1_rounded, color: GisamTheme.forest, size: 28),
              SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Solicitudes de amistad', style: TextStyle(color: GisamTheme.forest, fontWeight: FontWeight.w900, fontSize: 16)),
                SizedBox(height: 4),
                Text('Aquí aparecerán las solicitudes para que puedas aceptar o rechazar cada conexión.', style: TextStyle(color: GisamTheme.mutedText, height: 1.35)),
              ])),
            ]),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: const Color(0xFFEAF1E8), borderRadius: BorderRadius.circular(18)),
            child: const Row(children: [
              Icon(Icons.info_outline_rounded, color: GisamTheme.forest),
              SizedBox(width: 10),
              Expanded(child: Text('Las solicitudes todavía necesitan conexión con el nuevo servicio del backend. No se mostrarán solicitudes ficticias.', style: TextStyle(color: GisamTheme.forest, fontSize: 12, height: 1.35))),
            ]),
          ),
          const SizedBox(height: 24),
          const Text('RECORDATORIOS AMABLES', style: TextStyle(color: GisamTheme.mutedText, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.1)),
          const SizedBox(height: 10),
          _ReminderCard(icon: Icons.water_drop_rounded, color: const Color(0xFFE4EFF1), title: 'Un momento para tomar agua', detail: 'Si hace tiempo que no bebes, puedes hacer una pausa y tomar un poco de agua.'),
          _ReminderCard(icon: Icons.spa_rounded, color: const Color(0xFFEAF1E8), title: 'Haz una pausa', detail: 'Descansa la vista, respira con calma y vuelve a tu ritmo.'),
          _ReminderCard(icon: Icons.explore_rounded, color: const Color(0xFFFFF0D9), title: 'Explora GISAM', detail: 'Puedes revisar tus actividades, cuidar tu jardín o conversar con el asistente.'),
          const SizedBox(height: 8),
          const Text('Los recordatorios de esta pantalla son sugerencias visibles; todavía no son notificaciones programadas del dispositivo.', style: TextStyle(color: GisamTheme.mutedText, fontSize: 11, height: 1.4)),
        ],
      ),
    );
  }
}

class _ReminderCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String detail;
  const _ReminderCard({required this.icon, required this.color, required this.title, required this.detail});

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 9),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: GisamTheme.creamSurface, borderRadius: BorderRadius.circular(18), border: Border.all(color: GisamTheme.warmBorder)),
    child: Row(children: [
      Container(width: 42, height: 42, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(14)), child: Icon(icon, color: GisamTheme.forest)),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(color: GisamTheme.forest, fontWeight: FontWeight.w800)),
        const SizedBox(height: 3),
        Text(detail, style: const TextStyle(color: GisamTheme.mutedText, fontSize: 12, height: 1.35)),
      ])),
    ]),
  );
}
