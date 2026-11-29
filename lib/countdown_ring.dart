import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
/// the code or its countdown. When [expiresAtUnix] is given, the
/// dialog shows the live remaining seconds (v0.6.6).
Future<void> showBigCodeDialog(BuildContext context, String code,
    {int? expiresAtUnix}) {
  return showM3Dialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      content: _BigCodeContent(code: code, expiresAtUnix: expiresAtUnix),
      actions: [
        TextButton.icon(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: code));
            if (ctx.mounted) {
              ScaffoldMessenger.of(ctx).showSnackBar(
                const SnackBar(content: Text('配对码已复制。')),
              );
            }
          },
          icon: const Icon(Icons.content_copy),
          label: const Text('复制'),
        ),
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

/// Big-code dialog body; owns a 1-second timer while an expiry is
/// shown, and stops it at zero (v0.6.6).
class _BigCodeContent extends StatefulWidget {
  const _BigCodeContent({required this.code, this.expiresAtUnix});

  final String code;
  final int? expiresAtUnix;

  @override
  State<_BigCodeContent> createState() => _BigCodeContentState();
}

class _BigCodeContentState extends State<_BigCodeContent> {
  Timer? _timer;

  int get _left => widget.expiresAtUnix == null
      ? -1
      : widget.expiresAtUnix! -
          DateTime.now().millisecondsSinceEpoch ~/ 1000;

  @override
  void initState() {
    super.initState();
    if (widget.expiresAtUnix != null) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() {});
        if (_left <= 0) _timer?.cancel();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final spaced = widget.code.split('').join(' ');
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 8),
        Text(
          spaced,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.displayLarge?.copyWith(
                fontWeight: FontWeight.bold,
                letterSpacing: 4,
              ),
        ),
        const SizedBox(height: 16),
        const Text('念给对方听，或让对方照着输。'),
        if (widget.expiresAtUnix != null) ...[
          const SizedBox(height: 8),
          Text(
            _left > 0 ? '还剩 $_left 秒' : '配对码已失效，请重新生成。',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: _left > 0
                      ? Theme.of(context).colorScheme.onSurfaceVariant
                      : Theme.of(context).colorScheme.error,
                ),
          ),
        ],
      ],
    );
  }
}

/// Self-ticking pairing countdown row (v0.6.46): the ring plus the
/// '还剩 N 秒' line, ticking on its own so the hosting page no longer
/// rebuilds every second just to move the countdown. Owns the expiry
/// buzz (v0.6.6 semantics: exactly one mediumImpact on an observed
/// >0 -> 0 transition) and reports that transition once through
/// [onExpired], so the page flips its expired state a single time.
/// Callers give it a ValueKey keyed on [expiresAtUnix]: regenerating
/// the code swaps in a fresh state and re-arms the buzz. If created
/// with the code already expired it does NOT buzz (the old pages
/// started their tracker at 0, so an already-expired code never
/// buzzed); it only asks the page to show the expired state.
class PairingCountdown extends StatefulWidget {
  const PairingCountdown({
    super.key,
    required this.expiresAtUnix,
    required this.onExpired,
  });

  final int expiresAtUnix;
  final VoidCallback onExpired;

  @override
  State<PairingCountdown> createState() => _PairingCountdownState();
}

class _PairingCountdownState extends State<PairingCountdown> {
  Timer? _timer;
  int _lastLeft = 0;

  int get _left =>
      widget.expiresAtUnix - DateTime.now().millisecondsSinceEpoch ~/ 1000;

  @override
  void initState() {
    super.initState();
    _lastLeft = _left;
    if (_lastLeft <= 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onExpired();
      });
      return;
    }
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final left = _left;
      if (_lastLeft > 0 && left <= 0) {
        HapticFeedback.mediumImpact();
        _timer?.cancel();
        widget.onExpired();
        return;
      }
      _lastLeft = left;
      setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = _left;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CountdownRing(secondsLeft: left, totalSeconds: 300),
        const SizedBox(width: 10),
        Text('还剩 $left 秒，只能用一次。'),
      ],
    );
  }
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
