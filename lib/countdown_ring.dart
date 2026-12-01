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

/// Whether the big-code dialog shows its expired face (v0.6.99):
/// no expiry means it never expires; at the expiry second itself the
/// display already counts the code as dead — the same conservative
/// display rule the hosting cards use (the verifier's own boundary
/// is a separate ledger, v0.6.91).
bool bigCodeExpired(int? expiresAtUnix, int nowUnix) =>
    expiresAtUnix != null && nowUnix >= expiresAtUnix;

/// Whether a PairingCountdown's expiry flip may land on the
/// hosting card (v0.6.142): the countdown was built for
/// [builtForExpiry], but its crossing tick can fire in the
/// event-loop gap after a regeneration swapped the pairing
/// and before the frame carrying the new ValueKey disposes
/// the old countdown — an unconditional flip would present
/// the brand-new code as expired. The flip applies only
/// while the expiry it counted to is still the current
/// pairing's expiry. Value comparison is the right semantics
/// here (unlike the hello handler's identity check): the
/// countdown is keyed by expiry second, and a same-second
/// regeneration's new pairing genuinely expires at that
/// same second, so a flip at that second is correct for it.
bool pairingExpiryFlipApplies(int builtForExpiry, int? currentExpiry) =>
    currentExpiry != null && builtForExpiry == currentExpiry;

/// Full-size pairing code display (v0.4.7): for reading the code out
/// loud or showing it across the room. Display only — it never changes
/// the code or its countdown. When [expiresAtUnix] is given, the
/// dialog counts down live (v0.6.6) and, at expiry, flips to its
/// expired face and stops handing the dead code out (v0.6.99).
Future<void> showBigCodeDialog(BuildContext context, String code,
    {int? expiresAtUnix}) {
  return showM3Dialog<void>(
    context: context,
    builder: (_) => _BigCodeDialog(code: code, expiresAtUnix: expiresAtUnix),
  );
}

/// The big-code dialog as one stateful whole (v0.6.99): the timer and
/// the expiry state live here, so the digits and the action row read
/// the same ledger. Before, the body ticked on its own while the
/// actions were built statically by the caller — an expired code
/// stayed fully lit and 复制 / 朗读 kept handing it out, unlike both
/// hosting cards, which disable those actions at expiry. The expiry
/// flip is silent on purpose: the hosting page's PairingCountdown
/// under the dialog owns the buzz (v0.6.91), and the dialog never
/// closes itself — closing stays the user's tap.
class _BigCodeDialog extends StatefulWidget {
  const _BigCodeDialog({required this.code, this.expiresAtUnix});

  final String code;
  final int? expiresAtUnix;

  @override
  State<_BigCodeDialog> createState() => _BigCodeDialogState();
}

class _BigCodeDialogState extends State<_BigCodeDialog> {
  Timer? _timer;

  int get _nowUnix => DateTime.now().millisecondsSinceEpoch ~/ 1000;

  int get _left =>
      widget.expiresAtUnix == null ? -1 : widget.expiresAtUnix! - _nowUnix;

  bool get _expired => bigCodeExpired(widget.expiresAtUnix, _nowUnix);

  @override
  void initState() {
    super.initState();
    if (widget.expiresAtUnix != null && !_expired) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() {});
        if (_expired) _timer?.cancel();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.code));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('配对码已复制。')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final spaced = widget.code.split('').join(' ');
    final expired = _expired;
    final digitStyle = theme.textTheme.displayLarge?.copyWith(
      fontWeight: FontWeight.bold,
      letterSpacing: 4,
    );
    return AlertDialog(
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 8),
          fadeSwitch(
            context: context,
            ms: 200,
            child: Text(
              spaced,
              key: ValueKey<bool>(expired),
              textAlign: TextAlign.center,
              style: expired
                  ? digitStyle?.copyWith(
                      color: scheme.onSurfaceVariant.withOpacity(0.38),
                      decoration: TextDecoration.lineThrough,
                    )
                  : digitStyle,
            ),
          ),
          const SizedBox(height: 16),
          const Text('念给对方听，或让对方照着输。'),
          if (widget.expiresAtUnix != null) ...[
            const SizedBox(height: 8),
            Text(
              expired ? '配对码已失效，请重新生成。' : '还剩 $_left 秒',
              style: theme.textTheme.bodyMedium?.copyWith(
                    color: expired ? scheme.error : scheme.onSurfaceVariant,
                  ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton.icon(
          onPressed: expired ? null : _copy,
          icon: const Icon(Icons.content_copy),
          label: const Text('复制'),
        ),
        TextButton.icon(
          onPressed:
              expired ? null : () => speakPairingCode(context, widget.code),
          icon: const Icon(Icons.volume_up_outlined),
          label: const Text('朗读'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('关闭'),
        ),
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
