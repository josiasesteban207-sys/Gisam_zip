import 'package:flutter/material.dart';

import '../../core/gisam_controller.dart';
import '../../core/gisam_motion_feedback.dart';
import '../../core/services/gisam_account_service.dart';
import '../../core/services/gisam_economy.dart';

class ProfilePage extends StatefulWidget {
  final GisamController controller;
  final GisamEconomy economy;
  final GisamAccount? account;
  final Future<GisamAccount> Function() onSignIn;
  final Future<void> Function() onSignOut;

  const ProfilePage({
    super.key,
    required this.controller,
    required this.economy,
    required this.account,
    required this.onSignIn,
    required this.onSignOut,
  });

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool _accountActionInProgress = false;
  GisamAccount? _account;

  @override
  void initState() {
    super.initState();
    _account = widget.account;
  }

  @override
  void didUpdateWidget(covariant ProfilePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.account != widget.account) _account = widget.account;
  }

  Future<void> _accountAction() async {
    setState(() => _accountActionInProgress = true);
    try {
      if (_account == null) {
        final account = await widget.onSignIn();
        if (mounted) setState(() => _account = account);
      } else {
        await widget.onSignOut();
        if (mounted) setState(() => _account = null);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo completar la acción: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _accountActionInProgress = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final progress = widget.controller.progress;
    final account = _account;
    final colors = Theme.of(context).colorScheme;
    final displayName = account?.displayName ?? 'Usuario invitado';
    final avatarInitial =
        displayName.isEmpty ? 'G' : displayName.substring(0, 1);

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: widget.controller.refreshProfile,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 30),
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF315C46), Color(0xFF477A62)],
                ),
                borderRadius: BorderRadius.circular(30),
              ),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                          color: Colors.white.withValues(alpha: .85), width: 3),
                    ),
                    child: CircleAvatar(
                      radius: 43,
                      backgroundColor: const Color(0xFFFFEAF2),
                      foregroundImage: account?.photoUrl == null
                          ? null
                          : NetworkImage(account!.photoUrl!),
                      child: Text(
                        avatarInitial.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 30,
                          color: Color(0xFFD9799D),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 13),
                  Text(
                    displayName,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (account != null) ...[
                    const SizedBox(height: 4),
                    Text(account.email,
                        style: const TextStyle(color: Color(0xFFFFEAF2))),
                  ],
                  const SizedBox(height: 16),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .16),
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: Text(
                      'NIVEL ${progress.level}  ·  ${progress.xp} / ${progress.xpRequired} XP',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        letterSpacing: .5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            GisamPressFeedback(
              child: OutlinedButton.icon(
                onPressed: _accountActionInProgress ? null : _accountAction,
                icon: _accountActionInProgress
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(account == null
                        ? Icons.login_rounded
                        : Icons.logout_rounded),
                label: Text(account == null
                    ? 'Entrar o crear cuenta'
                    : 'Cerrar sesión'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  foregroundColor: const Color(0xFF315C46),
                  side: const BorderSide(color: Color(0xFF8BA88E)),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18)),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              account == null
                  ? 'Puedes entrar con correo y contraseña o continuar con Google.'
                  : 'Tu cuenta y tu progreso están asociados a GISAM.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.onSurfaceVariant, fontSize: 13),
            ),
            const SizedBox(height: 24),
            const _ProfileHeading('Tu progreso'),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.48,
              children: [
                _ProfileStat(
                    icon: Icons.stars_rounded,
                    label: 'Nivel',
                    value: '${progress.level}',
                    tint: const Color(0xFFF4A6C5)),
                _ProfileStat(
                    icon: Icons.bolt_rounded,
                    label: 'Experiencia',
                    value: '${progress.xp} XP',
                    tint: const Color(0xFFF9DCE7)),
                _ProfileStat(
                    icon: Icons.water_drop_rounded,
                    label: 'Agua',
                    value: '${progress.water}%',
                    tint: const Color(0xFFF8D5E3)),
                _ProfileStat(
                    icon: Icons.favorite_rounded,
                    label: 'Salud',
                    value: '${progress.health}%',
                    tint: const Color(0xFFF6D2E1)),
                _ProfileStat(
                    icon: Icons.sentiment_satisfied_alt,
                    label: 'Ánimo',
                    value: '${progress.happiness}%',
                    tint: const Color(0xFFFBE2EC)),
                _ProfileStat(
                    icon: Icons.paid_rounded,
                    label: 'Monedas',
                    value: '${widget.economy.coins}',
                    tint: const Color(0xFFF0D9E5)),
              ],
            ),
            const SizedBox(height: 20),
            const _ProfileHeading('Tu crecimiento'),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFAFC),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFFF4D6E2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.spa_rounded, color: Color(0xFFD9799D)),
                      const SizedBox(width: 9),
                      const Expanded(
                        child: Text('Experiencia para florecer',
                            style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: Color(0xFFD9799D))),
                      ),
                      Text('${progress.xp}/${progress.xpRequired}',
                          style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFAD6684))),
                    ],
                  ),
                  const SizedBox(height: 13),
                  GisamAnimatedProgress(
                    value: progress.progress,
                    minHeight: 10,
                    backgroundColor: const Color(0xFFF3DCE5),
                    color: const Color(0xFF8BA88E),
                    semanticsLabel: 'Experiencia para el siguiente nivel',
                  ),
                  const SizedBox(height: 9),
                  Text(
                    'Cada actividad que completas ayuda a que tu jardín siga creciendo.',
                    style:
                        TextStyle(color: colors.onSurfaceVariant, fontSize: 13),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileHeading extends StatelessWidget {
  final String title;
  const _ProfileHeading(this.title);

  @override
  Widget build(BuildContext context) => Text(
        title,
        style: const TextStyle(
          color: Color(0xFFD9799D),
          fontSize: 20,
          fontWeight: FontWeight.w800,
        ),
      );
}

class _ProfileStat extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color tint;

  const _ProfileStat({
    required this.icon,
    required this.label,
    required this.value,
    required this.tint,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFAFC),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0xFFF4D6E2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: tint,
              child: Icon(icon, size: 19, color: const Color(0xFFD9799D)),
            ),
            Text(label,
                style: const TextStyle(color: Color(0xFFAA7189), fontSize: 12)),
            Text(value,
                style: const TextStyle(
                    color: Color(0xFF315C46),
                    fontSize: 18,
                    fontWeight: FontWeight.w900)),
          ],
        ),
      );
}
