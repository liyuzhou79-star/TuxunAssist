import 'package:flutter/material.dart';

import 'motion.dart';

/// Small ring showing the remaining fraction of a pairing code's life
/// (v0.4.4). Pure display: not tappable, changes no pairing behaviour.
/// Turns error-coloured for the last 30 seconds.
class CountdownRing extends StatelessWidget {
  const CountdownRing({
    super.key,
    required this.secondsLeft,
    required this.totalSeconds,
  });

  final int secondsLeft;
  final int totalSeconds;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fraction = totalSeconds <= 0
        ? 0.0
        : (secondsLeft / totalSeconds).clamp(0.0, 1.0);
    return SizedBox(
      width: 38,
      height: 38,
      child: Stack(
        alignment: Alignment.center,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween<double>(end: fraction),
            duration: motionDuration(context, 600),
            curve: kEmphasizedDecelerate,
            builder: (context, value, _) => CircularProgressIndicator(
              value: value,
              strokeWidth: 3,
              backgroundColor: scheme.surfaceContainerHighest,
              color: secondsLeft <= 30 ? scheme.error : scheme.primary,
            ),
          ),
          Text(
            '$secondsLeft',
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ],
      ),
    );
  }
}
