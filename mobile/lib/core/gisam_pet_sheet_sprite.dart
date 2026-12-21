import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'services/gisam_economy.dart';

/// Sprite-sheet renderer for the five companions included in the official
/// GISAM sheets. The sheet is a 12-column x 5-row atlas:
/// dragon, snake, cat, dog and penguin.
class GisamPetSheetSprite extends StatefulWidget {
  const GisamPetSheetSprite({
    super.key,
    required this.pet,
    required this.size,
    required this.action,
    required this.actionRevision,
    this.onTap,
  });

  final GisamPetOption pet;
  final double size;
  final GisamPetAction action;
  final int actionRevision;
  final VoidCallback? onTap;

  @override
  State<GisamPetSheetSprite> createState() => _GisamPetSheetSpriteState();
}

class _GisamPetSheetSpriteState extends State<GisamPetSheetSprite>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _sheetPath =
      'assets/themes/pets/mascotas_animaciones_b.webp';
  static const _columns = 12;
  static const _rows = 5;

  static const _rowByPet = <String, int>{
    'dragon': 0,
    'snake': 1,
    'cat': 2,
    'dog': 3,
    'bird': 4,
    'penguin': 4,
  };

  ui.Image? _image;
  Object? _loadError;
  late final AnimationController _controller;
  bool _reduceMotion = false;
  bool _tickerEnabled = true;
  bool _appResumed = true;

  int get _row => _rowByPet[widget.pet.id] ?? 0;

  int get _firstFrame => switch (widget.action) {
        GisamPetAction.idle || GisamPetAction.sleep => 0,
        GisamPetAction.walk => 4,
        _ => 8,
      };

  int get _frameCount => 4;

  Duration get _duration => switch (widget.action) {
        GisamPetAction.walk => const Duration(milliseconds: 720),
        GisamPetAction.idle || GisamPetAction.sleep =>
          const Duration(milliseconds: 2200),
        _ => const Duration(milliseconds: 1050),
      };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _appResumed = lifecycle != AppLifecycleState.paused &&
        lifecycle != AppLifecycleState.detached;
    _controller = AnimationController(vsync: this)
      ..addListener(_refreshFrame);
    _loadSheet();
  }

  Future<void> _loadSheet() async {
    try {
      final data = await rootBundle.load(_sheetPath);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      codec.dispose();
      if (!mounted) {
        frame.image.dispose();
        return;
      }
      setState(() => _image = frame.image);
      _startAnimation();
    } catch (error) {
      if (mounted) setState(() => _loadError = error);
    }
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
  void didUpdateWidget(covariant GisamPetSheetSprite oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.action != widget.action ||
        oldWidget.actionRevision != widget.actionRevision ||
        oldWidget.pet.id != widget.pet.id) {
      _startAnimation();
    }
  }

  void _startAnimation() {
    if (_image == null) return;
    if (_reduceMotion || !_tickerEnabled || !_appResumed) {
      _controller.stop();
      _controller.value = 0;
      return;
    }
    _controller.duration = _duration;
    if (widget.action == GisamPetAction.walk ||
        widget.action == GisamPetAction.idle) {
      _controller.repeat();
    } else {
      _controller.forward(from: 0);
    }
  }

  void _refreshFrame() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller
      ..removeListener(_refreshFrame)
      ..dispose();
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    if (image == null) {
      return SizedBox(
        width: widget.size,
        height: widget.size,
        child: Center(
          child: _loadError == null
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(Icons.pets_rounded,
                  size: widget.size * .55,
                  color: Theme.of(context).colorScheme.primary),
        ),
      );
    }

    final frame = _reduceMotion
        ? 0
        : (_controller.value * _frameCount)
            .floor()
            .clamp(0, _frameCount - 1);
    final source = Rect.fromLTWH(
      image.width * ( _firstFrame + frame) / _columns,
      image.height * _row / _rows,
      image.width / _columns,
      image.height / _rows,
    );

    return GestureDetector(
      onTap: widget.onTap,
      child: Semantics(
        image: true,
        label: '${widget.pet.name}, ${widget.pet.personality}',
        child: CustomPaint(
          size: Size.square(widget.size),
          painter: _PetAtlasPainter(image: image, source: source),
        ),
      ),
    );
  }
}

class _PetAtlasPainter extends CustomPainter {
  const _PetAtlasPainter({required this.image, required this.source});

  final ui.Image image;
  final Rect source;

  @override
  void paint(Canvas canvas, Size size) {
    final inset = source.deflate(2);
    final destination = Rect.fromLTWH(
      size.width * .04,
      size.height * .04,
      size.width * .92,
      size.height * .92,
    );
    canvas.drawImageRect(
      image,
      inset,
      destination,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(covariant _PetAtlasPainter oldDelegate) =>
      oldDelegate.image != image || oldDelegate.source != source;
}
