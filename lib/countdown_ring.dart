import 'package:flutter/material.dart';

import 'motion.dart';
import 'native_bridge.dart';

/// Speak the pairing code aloud, digit by digit with pauses
/// (v0.5.6). One tap speaks it once; tap again to hear it again.
Future<void> speakPairingCode(BuildContext context, String code) async {
  final ok =
      await NativeBridge.speakText('配对码是：${code.split('').join('，')}');
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('这台手机没有可用的语音朗读。')),
    );
  }
}

/// Full-size pairing code display (v0.4.7): for reading the code out
/// loud or showing it across the room. Display only — it never changes
/// the code or its countdown.
Future<void> showBigCodeDialog(BuildContext context, String code) {
  final spaced = code.split('').join(' ');
  return showM3Dialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 8),
          Text(
            spaced,
            textAlign: TextAlign.center,
            style: Theme.of(ctx).textTheme.displayLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                  letterSpacing: 4,
                ),
          ),
          const SizedBox(height: 16),
          const Text('念给对方听，或让对方照着输。'),
        ],
      ),
      actions: [
        TextButton.icon(
          onPressed: () => speakPairingCode(ctx, code),
          icon: const Icon(Icons.volume_up_outlined),
          label: const Text('朗读'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('关闭'),
        ),
      ],
    ),
  );
}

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
