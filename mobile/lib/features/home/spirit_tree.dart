import 'dart:math' as math;
import 'package:flutter/material.dart';

class TreeGrowthStage {
  final int index;
  final String name;
  final String description;
  final int firstLevel;
  final int? nextLevel;
  const TreeGrowthStage(
      {required this.index,
      required this.name,
      required this.description,
      required this.firstLevel,
      required this.nextLevel});

  static const all = [
    TreeGrowthStage(
        index: 0,
        name: 'Semilla',
        description: 'Todo gran comienzo nace de algo pequeño.',
        firstLevel: 1,
        nextLevel: 3),
    TreeGrowthStage(
        index: 1,
        name: 'Brote',
        description: 'Tus primeros cuidados hacen aparecer nuevas hojas.',
        firstLevel: 3,
        nextLevel: 6),
    TreeGrowthStage(
        index: 2,
        name: 'Bonsái joven',
        description:
            'Tu constancia fortalece sus ramas y despierta sus flores.',
        firstLevel: 6,
        nextLevel: 10),
    TreeGrowthStage(
        index: 3,
        name: 'Bonsái florecido',
        description: 'Un jardín lleno de vida, construido paso a paso.',
        firstLevel: 10,
        nextLevel: null),
  ];

  static TreeGrowthStage forLevel(int level) => level >= 10
      ? all[3]
      : level >= 6
          ? all[2]
          : level >= 3
              ? all[1]
              : all[0];

  double progressToNext(int level, int xp, int xpRequired) {
    if (nextLevel == null) return 1;
    final position = level + xp / math.max(1, xpRequired);
    return ((position - firstLevel) / (nextLevel! - firstLevel))
        .clamp(0.0, 1.0)
        .toDouble();
  }
}

class SpiritTree extends StatefulWidget {
  final VoidCallback? onCare;
  final int stageIndex;
  const SpiritTree({super.key, this.onCare, this.stageIndex = 0});
  @override
  State<SpiritTree> createState() => _SpiritTreeState();
}

class _SpiritTreeState extends State<SpiritTree>
    with SingleTickerProviderStateMixin {
  static const _encouragements = [
    'Cada pequeño paso también te acerca a donde quieres estar.',
    'Respira: estás haciendo lo mejor que puedes, y eso es suficiente.',
    'Tu crecimiento no tiene que ser rápido para ser valioso.',
    'Date tiempo. Las cosas bonitas también florecen poco a poco.',
    'Confía en ti: ya has superado mucho para llegar hasta aquí.',
  ];
  late final AnimationController _petalAnimation = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 10),
  );
  bool _reduceMotion = false;
  int _encouragementIndex = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.of(context).disableAnimations;
    _syncPetalAnimation();
  }

  @override
  void didUpdateWidget(covariant SpiritTree oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncPetalAnimation();
  }

  void _syncPetalAnimation() {
    final shouldAnimate = widget.stageIndex >= 2 &&
        !_reduceMotion &&
        TickerMode.valuesOf(context).enabled;
    if (shouldAnimate && !_petalAnimation.isAnimating) {
      _petalAnimation.repeat();
    } else if (!shouldAnimate && _petalAnimation.isAnimating) {
      _petalAnimation.stop();
    }
  }

  @override
  void dispose() {
    _petalAnimation.dispose();
    super.dispose();
  }

  void _showEncouragement() {
    widget.onCare?.call();
    setState(() => _encouragementIndex =
        (_encouragementIndex + 1) % _encouragements.length);
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.favorite, color: Color(0xFFB98F9C)),
        title: const Text('Un mensaje para ti'),
        content: Text(_encouragements[_encouragementIndex]),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Gracias'))
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final stage = widget.stageIndex.clamp(0, 3);
    final info = TreeGrowthStage.all[stage];
    return Semantics(
      button: true,
      label: 'Árbol de GISAM, etapa: ${info.name}',
      hint: 'Toca para recibir una frase de aliento',
      child: SizedBox(
        width: 280,
        height: 300,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: _showEncouragement,
              child: Stack(fit: StackFit.expand, children: [
                const CustomPaint(painter: _GardenBackgroundPainter()),
                AnimatedSwitcher(
                  duration: _reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 680),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: ScaleTransition(
                      scale: Tween<double>(begin: .96, end: 1).animate(
                        CurvedAnimation(
                          parent: animation,
                          curve: Curves.easeOutCubic,
                        ),
                      ),
                      child: child,
                    ),
                  ),
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey(stage),
                    tween: Tween(begin: .94, end: 1),
                    duration: _reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 920),
                    curve: Curves.easeOutCubic,
                    builder: (context, growth, _) => CustomPaint(
                      painter: _TreeStagePainter(
                        stage: stage,
                        growth: growth,
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
                if (stage >= 2)
                  IgnorePointer(
                      child: RepaintBoundary(
                          child: CustomPaint(
                              painter:
                                  _FallingPetalsPainter(_petalAnimation)))),
                Positioned(
                  left: 10,
                  right: 10,
                  bottom: 8,
                  child: IgnorePointer(
                      child: Center(
                          child: DecoratedBox(
                    decoration: BoxDecoration(
                        color: const Color(0xFFFFF8EC).withValues(alpha: .93),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFEAD8C8))),
                    child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 5),
                        child: Text(info.name,
                            style: const TextStyle(
                                color: Color(0xFF315C46),
                                fontSize: 11,
                                fontWeight: FontWeight.w800))),
                  ))),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _GardenBackgroundPainter extends CustomPainter {
  const _GardenBackgroundPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    canvas.drawRect(
        rect,
        Paint()
          ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFC8D5D0), Color(0xFFE1E8DF), Color(0xFFF1EDE3)],
              stops: [0, .52, 1]).createShader(rect));
    final cloud = Paint()
      ..color = const Color(0xFFFFFDF8).withValues(alpha: .58);
    void drawCloud(double x, double y, double s) {
      canvas.drawOval(
          Rect.fromCenter(
              center: Offset(x, y + 8 * s), width: 76 * s, height: 23 * s),
          cloud);
      for (final p in [
        const Offset(-22, 1),
        const Offset(-5, -9),
        const Offset(14, -7),
        const Offset(29, 3)
      ]) {
        canvas.drawCircle(Offset(x + p.dx * s, y + p.dy * s), 17 * s, cloud);
      }
    }

    drawCloud(w * .17, h * .12, .68);
    drawCloud(w * .83, h * .19, .76);
    final far = Path()
      ..moveTo(0, h * .57)
      ..quadraticBezierTo(w * .2, h * .43, w * .38, h * .56)
      ..quadraticBezierTo(w * .62, h * .42, w * .78, h * .55)
      ..quadraticBezierTo(w * .9, h * .47, w, h * .54)
      ..lineTo(w, h * .76)
      ..lineTo(0, h * .76)
      ..close();
    canvas.drawPath(far, Paint()..color = const Color(0xFFB8C4B4));
    final near = Path()
      ..moveTo(0, h * .65)
      ..quadraticBezierTo(w * .22, h * .49, w * .47, h * .66)
      ..quadraticBezierTo(w * .72, h * .48, w, h * .64)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(near, Paint()..color = const Color(0xFFD8E0D4));
    final lawn = Path()
      ..moveTo(0, h * .75)
      ..quadraticBezierTo(w * .45, h * .66, w, h * .76)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(lawn, Paint()..color = const Color(0xFFE9E8DE));
    final grass = Paint()
      ..color = const Color(0xFFA4AE9A)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 22; i++) {
      final x = (i * 47.0 + 13) % w;
      final y = h * (.77 + (i % 5) * .045);
      canvas.drawLine(Offset(x, y), Offset(x - 4, y - 9), grass);
      canvas.drawLine(Offset(x, y), Offset(x + 5, y - 7), grass);
    }
    final petal = Paint()..color = const Color(0xFFDABCC0);
    for (final p in [
      Offset(w * .05, h * .88),
      Offset(w * .94, h * .86),
      Offset(w * .12, h * .96),
      Offset(w * .88, h * .97)
    ]) {
      for (var i = 0; i < 5; i++) {
        final a = math.pi * 2 * i / 5;
        canvas.drawCircle(p + Offset(math.cos(a), math.sin(a)) * 5, 4, petal);
      }
      canvas.drawCircle(p, 2.2, Paint()..color = const Color(0xFFE8D9B7));
    }
  }

  @override
  bool shouldRepaint(covariant _GardenBackgroundPainter oldDelegate) => false;
}

class _TreeStagePainter extends CustomPainter {
  const _TreeStagePainter({required this.stage, required this.growth});
  final int stage;
  final double growth;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final groundY = size.height * .79;
    final scale = .88 + .12 * growth;
    canvas.drawOval(
        Rect.fromCenter(
            center: Offset(cx, groundY + 12),
            width: size.width * .58,
            height: 17),
        Paint()..color = const Color(0xFFD8BEA5));
    final glow = Paint()
      ..shader = RadialGradient(colors: [
        const Color(0xFFE7D8D5).withValues(alpha: .28),
        const Color(0xFFE7D8D5).withValues(alpha: 0)
      ]).createShader(
          Rect.fromCircle(center: Offset(cx, size.height * .43), radius: 94));
    canvas.drawCircle(Offset(cx, size.height * .43), 94, glow);

    if (stage == 0) {
      canvas.drawOval(
          Rect.fromCenter(
              center: Offset(cx, groundY - 1), width: 58, height: 24),
          Paint()..color = const Color(0xFF988B7D));
      canvas.save();
      canvas.translate(cx, groundY - 15);
      canvas.rotate(-.24);
      canvas.drawOval(const Rect.fromLTWH(-13, -9, 26, 18),
          Paint()..color = const Color(0xFFB98754));
      canvas.restore();
      canvas.drawOval(
          Rect.fromCenter(
              center: Offset(cx - 4, groundY - 18), width: 6, height: 3),
          Paint()..color = const Color(0xFFE8C48C));
      _sparkle(canvas, Offset(cx + 38, groundY - 46), .8);
      return;
    }

    if (stage == 1) {
      canvas.save();
      canvas.translate(cx, groundY);
      canvas.scale(scale);
      final stem = Paint()
        ..color = const Color(0xFF927D69)
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset.zero, const Offset(0, -72), stem);
      final dark = Paint()..color = const Color(0xFFB98F9C);
      final light = Paint()..color = const Color(0xFFD3DDD0);
      canvas.save();
      canvas.translate(0, -54);
      canvas.rotate(-.62);
      canvas.drawOval(const Rect.fromLTWH(-31, -13, 34, 20), dark);
      canvas.restore();
      canvas.save();
      canvas.translate(0, -64);
      canvas.rotate(.58);
      canvas.drawOval(const Rect.fromLTWH(-2, -13, 34, 20), light);
      canvas.restore();
      canvas.drawOval(
          Rect.fromCenter(center: const Offset(0, -78), width: 14, height: 21),
          light);
      canvas.restore();
      _sparkle(canvas, Offset(cx + 48, groundY - 78), .8);
      return;
    }

    canvas.save();
    canvas.translate(cx, groundY);
    canvas.scale(scale);
    final mature = stage == 3;
    final trunk = Paint()
      ..color = const Color(0xFF927D69)
      ..strokeWidth = mature ? 11 : 8
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    // Tronco con curva en S y cambios de dirección: silueta clásica de bonsái.
    final path = Path()
      ..moveTo(0, 0)
      ..cubicTo(-9, -22, 9, -39, 3, -59)
      ..cubicTo(-3, -77, -19, -82, -17, -99)
      ..cubicTo(-15, -115, 2, -119, 12, -132)
      ..cubicTo(17, -139, 16, -145, 13, -151)
      ..moveTo(2, -57)
      ..cubicTo(15, -66, 27, -68, 38, -81)
      ..cubicTo(44, -88, 46, -96, 44, -103)
      ..moveTo(-14, -94)
      ..cubicTo(-28, -99, -37, -109, -43, -119)
      ..moveTo(-3, -119)
      ..cubicTo(-7, -130, -19, -135, -29, -139);
    canvas.drawPath(path, trunk);
    final branch = Paint()
      ..color = const Color(0xFFA18A73)
      ..strokeWidth = mature ? 4.8 : 3.8
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final fineBranches = Path()
      ..moveTo(38, -81)
      ..cubicTo(48, -91, 57, -99, 58, -111)
      ..moveTo(-42, -118)
      ..cubicTo(-52, -122, -57, -129, -59, -137)
      ..moveTo(11, -132)
      ..cubicTo(23, -139, 31, -144, 34, -153)
      ..moveTo(-28, -139)
      ..cubicTo(-36, -146, -39, -151, -38, -158);
    canvas.drawPath(fineBranches, branch);

    final greenDark = Paint()..color = const Color(0xFF315C46);
    final green = Paint()..color = const Color(0xFF91A18A);
    final greenLight = Paint()..color = const Color(0xFFD3DDD0);
    final pink = Paint()..color = const Color(0xFFD2AEB3);
    final pinkLight = Paint()..color = const Color(0xFFE2C9C9);
    final clusters = <(double, double, double, double, Paint)>[
      (-49, -123, 37, 30, green),
      (-25, -139, 42, 37, stage >= 2 ? pinkLight : greenLight),
      (14, -145, 46, 40, stage >= 2 ? pink : green),
      (43, -125, 39, 32, stage >= 2 ? pinkLight : greenLight),
      (0, -166, 43, 38, stage >= 2 ? pink : green),
      (-4, -112, 39, 31, greenDark),
    ];
    for (final (x, y, w, h, paint) in clusters) {
      final bounds = Rect.fromCenter(
        center: Offset(x, y),
        width: w * (mature ? 1.08 : .88),
        height: h * (mature ? 1.08 : .88),
      );
      canvas.drawOval(bounds, paint);
      canvas.drawOval(
        bounds.deflate(2.2),
        Paint()..color = Colors.white.withValues(alpha: .10),
      );
    }
    // Pequeñas hojas en los extremos para dar volumen a la copa.
    _leaf(canvas, const Offset(-59, -132), -0.55, greenDark);
    _leaf(canvas, const Offset(-39, -157), -0.35, greenLight);
    _leaf(canvas, const Offset(5, -178), 0.12, greenLight);
    _leaf(canvas, const Offset(34, -151), 0.55, greenDark);
    _leaf(canvas, const Offset(59, -132), 0.72, greenLight);
    _leaf(canvas, const Offset(20, -119), 0.38, green);
    final vein = Paint()
      ..color = Colors.white.withValues(alpha: .42)
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(-27, -139), const Offset(-18, -132), vein);
    canvas.drawLine(const Offset(10, -150), const Offset(19, -140), vein);
    canvas.drawLine(const Offset(38, -128), const Offset(47, -121), vein);
    final flowers = mature
        ? const [
            Offset(-48, -129),
            Offset(-20, -151),
            Offset(13, -162),
            Offset(39, -132),
            Offset(2, -119),
            Offset(54, -119)
          ]
        : const [Offset(-23, -144), Offset(20, -151), Offset(43, -125)];
    for (var i = 0; i < flowers.length; i++) {
      _flower(
          canvas, flowers[i], mature ? 4.8 : 3.5, i.isEven ? pink : pinkLight);
    }
    canvas.drawOval(
        Rect.fromCenter(center: const Offset(0, 1), width: 69, height: 13),
        Paint()..color = const Color(0xFFD9B8B7).withValues(alpha: .9));
    if (stage >= 2) {
      final pot = Path()
        ..moveTo(-48, 8)
        ..quadraticBezierTo(-42, 43, -31, 48)
        ..lineTo(31, 48)
        ..quadraticBezierTo(42, 43, 48, 8)
        ..close();
      canvas.drawOval(
          Rect.fromCenter(center: const Offset(0, 47), width: 100, height: 12),
          Paint()..color = const Color(0xFFB18F8D));
      canvas.drawPath(pot, Paint()..color = const Color(0xFFD2AEB3));
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(-23, 23), width: 15, height: 25),
        Paint()..color = Colors.white.withValues(alpha: .20),
      );
      canvas.drawPath(
          pot.shift(const Offset(0, -2)),
          Paint()
            ..color = const Color(0xFFE0C5C5)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
      canvas.drawOval(
          Rect.fromCenter(center: const Offset(0, 9), width: 100, height: 15),
          Paint()..color = const Color(0xFFB18F8D));
      canvas.drawOval(
          Rect.fromCenter(center: const Offset(0, 7), width: 91, height: 10),
          Paint()..color = const Color(0xFF315C46));
      _flower(canvas, const Offset(0, 29), 7, pinkLight);
      canvas.drawCircle(
          const Offset(-25, 25), 2, Paint()..color = const Color(0xFFFFDCE7));
      canvas.drawCircle(
          const Offset(27, 20), 2, Paint()..color = const Color(0xFFFFDCE7));
    }
    canvas.restore();

    if (mature) {
      _sparkle(canvas, Offset(cx - 66, size.height * .25), 1);
      _sparkle(canvas, Offset(cx + 66, size.height * .32), .75);
      _sparkle(canvas, Offset(cx + 2, size.height * .10), .65);
    }
  }

  void _leaf(Canvas canvas, Offset center, double angle, Paint color) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    final leaf = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(13, -17, 27, -4)
      ..quadraticBezierTo(17, 10, 0, 0)
      ..close();
    canvas.drawPath(leaf, color);
    canvas.drawPath(
      leaf,
      Paint()
        ..color = Colors.white.withValues(alpha: .24)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    canvas.drawLine(
      Offset.zero,
      const Offset(22, -3),
      Paint()
        ..color = Colors.white.withValues(alpha: .5)
        ..strokeWidth = 1,
    );
    canvas.restore();
  }

  void _flower(Canvas canvas, Offset center, double radius, Paint color) {
    for (var i = 0; i < 6; i++) {
      final angle = math.pi * 2 * i / 6 - math.pi / 2;
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(angle);
      final petal = Rect.fromCenter(
          center: Offset(0, -radius * .78),
          width: radius * .82,
          height: radius * 1.18);
      canvas.drawOval(petal, color);
      canvas.drawOval(petal.deflate(radius * .16),
          Paint()..color = Colors.white.withValues(alpha: .28));
      canvas.restore();
    }
    canvas.drawCircle(
        center, radius * .34, Paint()..color = const Color(0xFFE7D4A8));
    canvas.drawCircle(
        center, radius * .16, Paint()..color = const Color(0xFFF5EBD4));
  }

  void _sparkle(Canvas canvas, Offset center, double size) {
    final path = Path()
      ..moveTo(center.dx, center.dy - 5 * size)
      ..quadraticBezierTo(
          center.dx + size, center.dy, center.dx, center.dy + 5 * size)
      ..quadraticBezierTo(
          center.dx - size, center.dy, center.dx, center.dy - 5 * size);
    canvas.drawPath(
        path, Paint()..color = const Color(0xFFD8C49F).withValues(alpha: .58));
    canvas.drawCircle(center, 1.2 * size, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _TreeStagePainter old) =>
      old.stage != stage || old.growth != growth;
}

class _FallingPetalsPainter extends CustomPainter {
  _FallingPetalsPainter(this.animation) : super(repaint: animation);
  final Animation<double> animation;
  static const _petals = [
    (0.22, 0.03, Color(0xFFF3AFC4)),
    (0.43, 0.19, Color(0xFFE9DADA)),
    (0.72, 0.36, Color(0xFFC9A5AE)),
    (0.32, 0.55, Color(0xFFE6D0D0)),
    (0.81, 0.73, Color(0xFFF3AFC4)),
    (0.57, 0.91, Color(0xFFE9DADA)),
  ];
  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < _petals.length; i++) {
      final (startX, offset, color) = _petals[i];
      final progress = (animation.value + offset) % 1;
      final x =
          (startX + math.sin(progress * math.pi * 2 + i) * .025) * size.width;
      final y = (progress * 1.15 - .08) * size.height;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(progress * math.pi * 2 + i * .8);
      final petal = Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(4.5, -3.5, 8, 0)
        ..quadraticBezierTo(4.5, 3.5, 0, 0)
        ..close();
      canvas.drawPath(petal, Paint()..color = color.withValues(alpha: .9));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _FallingPetalsPainter old) =>
      old.animation != animation;
}
