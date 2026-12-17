import 'package:flutter/material.dart';

/// Subtle press response that preserves the wrapped control's semantics/actions.
class GisamPressFeedback extends StatefulWidget {
  final Widget child;
  const GisamPressFeedback({super.key, required this.child});

  @override
  State<GisamPressFeedback> createState() => _GisamPressFeedbackState();
}

class _GisamPressFeedbackState extends State<GisamPressFeedback> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value && mounted) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return Listener(
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: !reduceMotion && _pressed ? .985 : 1,
        duration:
            reduceMotion ? Duration.zero : const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// Progress indicator with a restrained fill transition and native semantics.
class GisamAnimatedProgress extends StatelessWidget {
  final double value;
  final double minHeight;
  final Color backgroundColor;
  final Color color;
  final String? semanticsLabel;

  const GisamAnimatedProgress({
    super.key,
    required this.value,
    required this.backgroundColor,
    required this.color,
    this.minHeight = 8,
    this.semanticsLabel,
  });

  @override
  Widget build(BuildContext context) {
    final target = value.clamp(0.0, 1.0).toDouble();
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: target),
      duration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 650),
      curve: Curves.easeOutCubic,
      builder: (context, animatedValue, _) => ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: LinearProgressIndicator(
          value: animatedValue,
          minHeight: minHeight,
          backgroundColor: backgroundColor,
          color: color,
          semanticsLabel: semanticsLabel,
          semanticsValue: '${(target * 100).round()}%',
        ),
      ),
    );
  }
}
