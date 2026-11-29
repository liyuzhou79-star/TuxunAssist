import 'dart:async';

import 'package:flutter/material.dart';

/// Motion tokens (Material 3 emphasized easing + tiered durations).
/// Single source for the values written in docs/INTERACTION.md.
const Cubic kEmphasizedDecelerate = Cubic(0.2, 0.0, 0.0, 1.0);
const Cubic kEmphasizedAccelerate = Cubic(0.3, 0.0, 0.8, 0.15);

/// Gentle overshoot for press-release spring-back.
const Cubic kPressRelease = Cubic(0.34, 1.3, 0.64, 1.0);

/// Tiered duration that collapses to zero when the system asks to
/// reduce motion (MediaQuery.disableAnimations).
Duration motionDuration(BuildContext context, int ms) =>
    MediaQuery.of(context).disableAnimations
        ? Duration.zero
        : Duration(milliseconds: ms);

/// AnimatedSwitcher with emphasized curves in both directions; the
/// outgoing child leaves faster (2/3) than the incoming one arrives.
AnimatedSwitcher fadeSwitch({
  required BuildContext context,
  required int ms,
  required Widget child,
}) {
  return AnimatedSwitcher(
    duration: motionDuration(context, ms),
    reverseDuration: motionDuration(context, (ms * 2) ~/ 3),
    switchInCurve: kEmphasizedDecelerate,
    switchOutCurve: kEmphasizedAccelerate,
    child: child,
  );
}

/// The one dialog entrance for the whole app (v0.4.2): fade + scale
/// 0.92 -> 1, 300 ms emphasized-decelerate in, 200 ms
/// emphasized-accelerate out; durations collapse under reduced motion.
Future<T?> showM3Dialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  final reduce = MediaQuery.of(context).disableAnimations;
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black54,
    pageBuilder: (ctx, _, __) => builder(ctx),
    transitionDuration:
        reduce ? Duration.zero : const Duration(milliseconds: 300),
    transitionBuilder: (ctx, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: kEmphasizedDecelerate,
        reverseCurve: kEmphasizedAccelerate,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.92, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// Staggered entrance: fade + slight rise, emphasized-decelerate,
/// 450 ms, delayed by [delayMs]. Shows instantly under reduced motion.
class Entrance extends StatefulWidget {
  const Entrance({super.key, required this.delayMs, required this.child});

  final int delayMs;
  final Widget child;

  @override
  State<Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<Entrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );
  late final Animation<double> _fade =
      CurvedAnimation(parent: _controller, curve: kEmphasizedDecelerate);
  late final Animation<Offset> _slide = Tween<Offset>(
    begin: const Offset(0, 0.045),
    end: Offset.zero,
  ).animate(_fade);
  bool _started = false;
  Timer? _delay;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.of(context).disableAnimations) {
      _controller.value = 1;
      return;
    }
    _delay = Timer(Duration(milliseconds: widget.delayMs), () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _delay?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}
