import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'services/gisam_economy.dart';
import 'gisam_pet_sheet_sprite.dart';

/// Plays one small, cached frame sequence for the currently visible pet.
/// AnimationController respects Flutter's TickerMode when a route is covered.
class GisamPetSprite extends StatefulWidget {
  final GisamPetOption pet;
  final double size;
  final GisamPetAction action;
  final int actionRevision;
  final VoidCallback? onTap;

  const GisamPetSprite({
    super.key,
    required this.pet,
    required this.size,
    this.action = GisamPetAction.idle,
    this.actionRevision = 0,
    this.onTap,
  });

  @override
  State<GisamPetSprite> createState() => _GisamPetSpriteState();
}

class _GisamPetSpriteState extends State<GisamPetSprite>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _controller;
  final _random = math.Random();
  Timer? _idleTimer;
  int _frameIndex = 0;
  bool _reduceMotion = false;
  bool _tickerEnabled = true;
  bool _appResumed = true;

  GisamPetAction get _displayAction =>
      widget.pet.supportsAnimation(widget.action)
          ? widget.action
          : GisamPetAction.idle;

  List<String> get _frames {
    return widget.pet.framesFor(_displayAction);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lifecycleState = WidgetsBinding.instance.lifecycleState;
    _appResumed = lifecycleState != AppLifecycleState.paused &&
        lifecycleState != AppLifecycleState.detached;
    _controller = AnimationController(vsync: this)..addListener(_syncFrame);
    _controller.addStatusListener(_onStatus);
    _startAnimation();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.of(context).disableAnimations;
    _tickerEnabled = TickerMode.valuesOf(context).enabled;
    _startAnimation();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appResumed = state == AppLifecycleState.resumed;
    _startAnimation();
  }

  @override
  void didUpdateWidget(covariant GisamPetSprite oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pet.id != widget.pet.id ||
        oldWidget.action != widget.action ||
        oldWidget.actionRevision != widget.actionRevision) {
      _startAnimation();
    }
  }

  void _startAnimation() {
    _idleTimer?.cancel();
    _frameIndex = 0;
    if (_reduceMotion || !_tickerEnabled || !_appResumed) {
      _controller.stop();
      if (mounted) setState(() {});
      return;
    }
    final frames = _frames;
    if (frames.length < 2) {
      if (widget.pet.isVectorPet) {
        _controller.duration = _displayAction == GisamPetAction.walk
            ? const Duration(milliseconds: 520)
            : const Duration(milliseconds: 5200);
        if (_displayAction == GisamPetAction.walk ||
            _displayAction == GisamPetAction.idle) {
          _controller.repeat();
        } else {
          _controller.forward(from: 0);
        }
      } else {
        _controller.stop();
      }
      if (mounted) setState(() {});
      return;
    }

    _controller.duration =
        widget.pet.frameDurationFor(_displayAction) * frames.length;
    if (_displayAction == GisamPetAction.walk) {
      _controller.repeat();
    } else {
      _controller.forward(from: 0);
    }
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed &&
        _displayAction == GisamPetAction.idle &&
        mounted) {
      _idleTimer = Timer(
        Duration(milliseconds: 2600 + _random.nextInt(3600)),
        () {
          if (mounted && _displayAction == GisamPetAction.idle) {
            _controller.forward(from: 0);
          }
        },
      );
    }
  }

  void _syncFrame() {
    final frames = _frames;
    if (frames.length < 2) return;
    final next =
        (_controller.value * frames.length).floor().clamp(0, frames.length - 1);
    if (next != _frameIndex && mounted) {
      setState(() => _frameIndex = next);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _idleTimer?.cancel();
    _controller
      ..removeListener(_syncFrame)
      ..removeStatusListener(_onStatus)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const sheetPets = {'dragon', 'snake', 'cat', 'dog', 'bird', 'penguin'};
    if (sheetPets.contains(widget.pet.id)) {
      return GisamPetSheetSprite(
        pet: widget.pet,
        size: widget.size,
        action: _displayAction,
        actionRevision: widget.actionRevision,
        onTap: widget.onTap,
      );
    }

    final frames = _frames;
    final asset = frames.isEmpty
        ? widget.pet.sprite
        : frames[_frameIndex.clamp(0, frames.length - 1).toInt()];

    return GestureDetector(
      onTap: widget.onTap,
      child: Semantics(
        image: true,
        label: '${widget.pet.name}, ${widget.pet.personality}',
        child: widget.pet.isVectorPet
            ? AnimatedBuilder(
                animation: _controller,
                builder: (_, __) => CustomPaint(
                  size: Size.square(widget.size),
                  painter: _GardenPetPainter(
                    petId: widget.pet.id,
                    action:
                        _reduceMotion ? GisamPetAction.idle : _displayAction,
                    phase: _reduceMotion ? 0 : _controller.value,
                  ),
                ),
              )
            : Image.asset(
                asset,
                width: widget.size,
                height: widget.size,
                cacheWidth: (widget.size * 2).round(),
                cacheHeight: (widget.size * 2).round(),
                fit: BoxFit.contain,
                alignment: Alignment.bottomCenter,
                errorBuilder: (_, __, ___) => Icon(
                  Icons.pets,
                  size: widget.size * 0.6,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
      ),
    );
  }
}

/// Original vector companions used when a pet has no raster sprite sheet.
class _GardenPetPainter extends CustomPainter {
  const _GardenPetPainter({
    required this.petId,
    required this.action,
    required this.phase,
  });

  final String petId;
  final GisamPetAction action;
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / 100;
    canvas.save();
    canvas.scale(scale);
    final isActiveMotion = action == GisamPetAction.walk ||
        action == GisamPetAction.play ||
        action == GisamPetAction.celebrate;
    final bounce = isActiveMotion
        ? math.sin(phase * math.pi * 2) * 3.2
        : math.sin(phase * math.pi * 2) * .35;
    final breathing = action == GisamPetAction.idle
        ? math.sin(phase * math.pi * 2) * .012
        : 0.0;
    final tilt = action == GisamPetAction.walk
        ? math.sin(phase * math.pi * 2) * .08
        : 0.0;
    canvas.translate(50, 55);
    canvas.scale(1, 1 + breathing);
    canvas.translate(-50, -55);
    canvas.translate(0, -bounce);
    canvas.translate(50, 55);
    canvas.rotate(tilt);
    canvas.translate(-50, -55);

    final shadow = Paint()..color = const Color(0x1FA61E5A);
    canvas.drawOval(const Rect.fromLTWH(18, 83, 64, 9), shadow);

    switch (petId) {
      case 'bunny':
        _paintBunny(canvas, phase);
      case 'bird':
        _paintBird(canvas, phase);
      case 'dog':
        _paintDog(canvas, phase);
      case 'dragon':
        _paintDragon(canvas, phase);
      case 'snake':
        _paintSnake(canvas, phase);
      default:
        _paintBunny(canvas, phase);
    }
    canvas.restore();
  }

  double _blinkAmount(double phase) {
    const blinkStart = .82;
    const blinkEnd = .90;
    final progress = (phase - blinkStart) / (blinkEnd - blinkStart);
    if (progress < 0 || progress > 1) return 0;
    return math.sin(progress * math.pi);
  }

  void _drawEye(
    Canvas canvas,
    Offset center,
    double radius,
    double blink,
    Paint ink,
    Paint highlight,
  ) {
    final eyeHeight = math.max(1.1, radius * 2 * (1 - .92 * blink));
    canvas.drawOval(
      Rect.fromCenter(
        center: center,
        width: radius * 2,
        height: eyeHeight,
      ),
      ink,
    );
    if (blink < .55) {
      canvas.drawCircle(
        Offset(center.dx - radius * .3, center.dy - radius * .3),
        radius * .34,
        highlight,
      );
    }
  }

  void _paintBunny(Canvas canvas, double phase) {
    final fur = Paint()..color = const Color(0xFFFFF9F0);
    final furShade = Paint()..color = const Color(0xFFE9DCCB);
    final pink = Paint()..color = const Color(0xFFE9A9B7);
    final white = Paint()..color = Colors.white;
    final ink = Paint()..color = const Color(0xFF51483F);
    final blush = Paint()
      ..color = const Color(0xFFF2B6BD).withValues(alpha: .72);

    // Ears are drawn behind the head, with soft rounded ends.
    canvas.save();
    canvas.translate(38, 31);
    canvas.rotate(-.16 + math.sin(phase * math.pi * 2) * .025);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          const Rect.fromLTWH(-9, -25, 15, 43), const Radius.circular(9)),
      fur,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          const Rect.fromLTWH(-5, -19, 7, 30), const Radius.circular(5)),
      pink,
    );
    canvas.restore();
    canvas.save();
    canvas.translate(61, 30);
    canvas.rotate(.13 - math.sin(phase * math.pi * 2) * .02);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          const Rect.fromLTWH(-5, -27, 15, 44), const Radius.circular(9)),
      fur,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          const Rect.fromLTWH(-1, -20, 7, 31), const Radius.circular(5)),
      pink,
    );
    canvas.restore();

    // Body, paws and tail.
    canvas.drawCircle(const Offset(75, 68), 8, furShade);
    canvas.drawOval(const Rect.fromLTWH(27, 51, 48, 36), fur);
    canvas.drawOval(const Rect.fromLTWH(39, 74, 17, 13), furShade);
    canvas.drawOval(const Rect.fromLTWH(57, 74, 17, 13), furShade);
    canvas.drawOval(const Rect.fromLTWH(42, 57, 25, 24), white);

    // Head and cheeks.
    canvas.drawCircle(const Offset(50, 43), 25, fur);
    canvas.drawCircle(const Offset(31, 50), 5, blush);
    canvas.drawCircle(const Offset(69, 50), 5, blush);
    final blink = _blinkAmount(phase);
    _drawEye(canvas, const Offset(42, 42), 2.5, blink, ink, white);
    _drawEye(canvas, const Offset(58, 42), 2.5, blink, ink, white);
    final nose = Path()
      ..moveTo(47, 49)
      ..quadraticBezierTo(50, 46, 53, 49)
      ..quadraticBezierTo(50, 54, 47, 49);
    canvas.drawPath(nose, pink);
    final mouth = Paint()
      ..color = const Color(0xFF8A6B65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(50, 53), const Offset(50, 56), mouth);
    canvas.drawArc(const Rect.fromLTWH(44, 53, 6, 5), 0, 1.2, false, mouth);
    canvas.drawArc(const Rect.fromLTWH(50, 53, 6, 5), 1.9, 1.2, false, mouth);

    // Small leaf-shaped collar tag.
    canvas.drawCircle(
        const Offset(50, 68), 3.2, Paint()..color = const Color(0xFFE98DB4));
  }

  void _paintBird(Canvas canvas, double phase) {
    final body = Paint()..color = const Color(0xFFFFD477);
    final light = Paint()..color = const Color(0xFFFFE7A8);
    final wing = Paint()..color = const Color(0xFFEBAE54);
    final ink = Paint()..color = const Color(0xFF51483F);
    final white = Paint()..color = Colors.white;
    final beak = Paint()..color = const Color(0xFFE88F63);
    final feet = Paint()
      ..color = const Color(0xFFB97855)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // Tail feathers and feet.
    final tail = Path()
      ..moveTo(67, 62)
      ..quadraticBezierTo(83, 55, 86, 43)
      ..quadraticBezierTo(89, 62, 73, 72)
      ..close();
    canvas.drawPath(tail, wing);
    canvas.drawLine(const Offset(43, 79), const Offset(40, 86), feet);
    canvas.drawLine(const Offset(40, 86), const Offset(35, 86), feet);
    canvas.drawLine(const Offset(59, 79), const Offset(62, 86), feet);
    canvas.drawLine(const Offset(62, 86), const Offset(67, 86), feet);

    // Rounded body and wing.
    canvas.drawOval(const Rect.fromLTWH(23, 37, 55, 47), body);
    canvas.drawOval(const Rect.fromLTWH(34, 57, 30, 22), light);
    canvas.save();
    canvas.translate(49, 59);
    canvas.rotate(math.sin(phase * math.pi * 2) * .08);
    canvas.drawOval(const Rect.fromLTWH(-8, -9, 25, 23), wing);
    canvas.restore();

    // Crest feathers.
    final crest = Path()
      ..moveTo(43, 19)
      ..quadraticBezierTo(38, 8, 48, 13)
      ..quadraticBezierTo(50, 5, 55, 15)
      ..quadraticBezierTo(64, 9, 61, 22)
      ..close();
    canvas.drawPath(crest, wing);

    // Head, eyes and cheerful beak.
    canvas.drawCircle(const Offset(51, 37), 23, body);
    _drawEye(canvas, const Offset(43, 35), 3, _blinkAmount(phase), ink, white);
    final beakPath = Path()
      ..moveTo(58, 39)
      ..lineTo(72, 44)
      ..lineTo(58, 49)
      ..close();
    canvas.drawPath(beakPath, beak);
    canvas.drawCircle(const Offset(37, 47), 4,
        Paint()..color = const Color(0xFFF2B6BD).withValues(alpha: .65));
    canvas.drawArc(
      const Rect.fromLTWH(38, 40, 13, 10),
      .15,
      1.6,
      false,
      Paint()
        ..color = const Color(0xFF8A6B65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
  }

  void _paintDog(Canvas canvas, double phase) {
    final fur = Paint()..color = const Color(0xFFE9B879);
    final cream = Paint()..color = const Color(0xFFFFE8C9);
    final ear = Paint()..color = const Color(0xFFB87952);
    final ink = Paint()..color = const Color(0xFF51483F);
    final white = Paint()..color = Colors.white;
    final pink = Paint()..color = const Color(0xFFE9A9B7);
    final collar = Paint()..color = const Color(0xFFE58FA8);
    final wag = math.sin(phase * math.pi * 2) * .32;
    canvas.save();
    canvas.translate(78, 65);
    canvas.rotate(wag);
    canvas.drawCircle(const Offset(0, 0), 10, fur);
    canvas.restore();
    canvas.drawOval(const Rect.fromLTWH(25, 52, 52, 34), fur);
    canvas.drawOval(const Rect.fromLTWH(36, 72, 17, 14), cream);
    canvas.drawOval(const Rect.fromLTWH(58, 72, 17, 14), cream);
    canvas.drawOval(const Rect.fromLTWH(20, 25, 18, 31), ear);
    canvas.drawOval(const Rect.fromLTWH(62, 25, 18, 31), ear);
    canvas.drawCircle(const Offset(50, 43), 25, fur);
    canvas.drawOval(const Rect.fromLTWH(34, 46, 32, 22), cream);
    final blink = _blinkAmount(phase);
    _drawEye(canvas, const Offset(42, 40), 2.8, blink, ink, white);
    _drawEye(canvas, const Offset(58, 40), 2.8, blink, ink, white);
    canvas.drawCircle(const Offset(50, 51), 4, ink);
    canvas.drawCircle(const Offset(34, 51), 4, pink);
    canvas.drawCircle(const Offset(66, 51), 4, pink);
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(36, 66, 28, 7), const Radius.circular(4)),
        collar);
    canvas.drawCircle(
        const Offset(50, 73), 3, Paint()..color = const Color(0xFFFFD477));
  }

  void _paintDragon(Canvas canvas, double phase) {
    final scale = Paint()..color = const Color(0xFF75B8D4);
    final body = Paint()..color = const Color(0xFFB9E5F0);
    final belly = Paint()..color = const Color(0xFFEAF8F6);
    final spike = Paint()..color = const Color(0xFF4E91B9);
    final ink = Paint()..color = const Color(0xFF34566A);
    final white = Paint()..color = Colors.white;
    final wing = Paint()..color = const Color(0xFF8ED0E2).withValues(alpha: .9);
    final flap = math.sin(phase * math.pi * 2) * .10;
    final leftWing = Path()
      ..moveTo(39, 54)
      ..quadraticBezierTo(5, 20, 14, 67)
      ..quadraticBezierTo(25, 75, 42, 70)
      ..close();
    final rightWing = Path()
      ..moveTo(61, 54)
      ..quadraticBezierTo(95, 20, 86, 67)
      ..quadraticBezierTo(75, 75, 58, 70)
      ..close();
    canvas.save();
    canvas.translate(50, 55);
    canvas.rotate(-flap);
    canvas.translate(-50, -55);
    canvas.drawPath(leftWing, wing);
    canvas.drawPath(rightWing, wing);
    canvas.restore();
    canvas.drawOval(const Rect.fromLTWH(25, 53, 50, 31), body);
    canvas.drawOval(const Rect.fromLTWH(38, 66, 28, 15), belly);
    canvas.drawCircle(const Offset(50, 39), 23, body);
    final horns = Path()
      ..moveTo(34, 24)
      ..lineTo(28, 8)
      ..lineTo(43, 20)
      ..close()
      ..moveTo(58, 20)
      ..lineTo(73, 8)
      ..lineTo(66, 27)
      ..close();
    canvas.drawPath(horns, spike);
    for (var i = 0; i < 4; i++) {
      final x = 38.0 + i * 8;
      final p = Path()
        ..moveTo(x, 55)
        ..lineTo(x + 4, 45)
        ..lineTo(x + 8, 55)
        ..close();
      canvas.drawPath(p, scale);
    }
    final blink = _blinkAmount(phase);
    _drawEye(canvas, const Offset(42, 38), 2.7, blink, ink, white);
    _drawEye(canvas, const Offset(58, 38), 2.7, blink, ink, white);
    canvas.drawOval(const Rect.fromLTWH(44, 47, 12, 7), belly);
    canvas.drawCircle(const Offset(50, 50), 2, ink);
    canvas.drawCircle(
        const Offset(35, 48), 4, Paint()..color = const Color(0xFFF2B6BD));
    canvas.drawCircle(
        const Offset(65, 48), 4, Paint()..color = const Color(0xFFF2B6BD));
    canvas.drawOval(const Rect.fromLTWH(20, 76, 17, 10), body);
    canvas.drawOval(const Rect.fromLTWH(63, 76, 17, 10), body);
  }

  void _paintSnake(Canvas canvas, double phase) {
    final body = Paint()..color = const Color(0xFFB88BD6);
    final pink = Paint()..color = const Color(0xFFE9A9B7);
    final ink = Paint()..color = const Color(0xFF51483F);
    final white = Paint()..color = Colors.white;
    final flower = Paint()..color = const Color(0xFFFFD477);
    final path = Path()
      ..moveTo(18, 79)
      ..cubicTo(5, 61, 29, 48, 45, 67)
      ..cubicTo(61, 88, 86, 76, 76, 58)
      ..cubicTo(70, 47, 55, 52, 56, 39);
    final snakeStroke = Paint()
      ..color = const Color(0xFFB88BD6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 17
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, snakeStroke);
    final bellyStroke = Paint()
      ..color = const Color(0xFFE8C8EE)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, bellyStroke);
    canvas.drawCircle(const Offset(56, 34), 15, body);
    final blink = _blinkAmount(phase);
    _drawEye(canvas, const Offset(50, 32), 2.1, blink, ink, white);
    _drawEye(canvas, const Offset(62, 32), 2.1, blink, ink, white);
    canvas.drawCircle(const Offset(56, 40), 2.2, pink);
    canvas.drawLine(
        const Offset(56, 42),
        const Offset(56, 48),
        Paint()
          ..color = pink.color
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round);
    for (var i = 0; i < 5; i++) {
      final a = (i * math.pi * 2 / 5) + phase * .08;
      canvas.drawCircle(
          Offset(70 + math.cos(a) * 5, 17 + math.sin(a) * 5), 3.1, pink);
    }
    canvas.drawCircle(const Offset(70, 17), 2.4, flower);
  }

  @override
  bool shouldRepaint(covariant _GardenPetPainter oldDelegate) =>
      oldDelegate.petId != petId ||
      oldDelegate.action != action ||
      oldDelegate.phase != phase;
}
