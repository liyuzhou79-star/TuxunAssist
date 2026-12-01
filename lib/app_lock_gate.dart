import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_lock.dart';
import 'app_settings.dart';
import 'main.dart';
import 'native_bridge.dart';

/// The app-lock gate (v0.6.207): an overlay over the whole
/// app UI, engaged on a cold start and on return from the
/// background past the grace. It is an OVERLAY, never a
/// replacement — the pages underneath stay mounted, so a
/// live session's timers and socket keep running while
/// locked, and the native stop surfaces (notification,
/// floating bar) keep working without unlocking. The lock
/// itself calls no session API and freezes nothing.
class AppLockGate extends StatefulWidget {
  const AppLockGate({super.key, required this.child});

  final Widget child;

  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate> with WidgetsBindingObserver {
  /// Until the first settings read lands, a plain surface
  /// covers the UI: the home page must never flash
  /// unlocked before the gate knows whether it is armed.
  bool _checking = true;
  bool _locked = false;
  bool _armed = false;
  String _storedPin = '';
  DateTime? _awayAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _arm(coldStart: true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// (Re)reads the lock settings. On a cold start an armed
  /// lock engages immediately; on a background return the
  /// caller's grace decision governs instead.
  Future<void> _arm({required bool coldStart}) async {
    final enabled = await AppSettings.appLockEnabled();
    final pin = await AppSettings.appLockPin();
    if (!mounted) return;
    _armed = enabled && pin.isNotEmpty;
    _storedPin = pin;
    if (coldStart) {
      setState(() => _checking = false);
      if (shouldRelock(
          awaySeconds: null, enabled: enabled, hasPin: pin.isNotEmpty)) {
        _engage();
      }
    }
  }

  void _engage() {
    if (_locked) return;
    setState(() => _locked = true);
    appLockEngaged.value = true;
  }

  void _disengage() {
    setState(() => _locked = false);
    appLockEngaged.value = false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _awayAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final awayAt = _awayAt;
      _awayAt = null;
      // Re-read the settings on every return: the owner
      // may have armed or disarmed the lock during this
      // app's own foreground time.
      unawaited(_arm(coldStart: false).then((_) {
        if (!mounted || awayAt == null) return;
        final away = DateTime.now().difference(awayAt).inSeconds;
        if (shouldRelock(
            awaySeconds: away,
            enabled: _armed,
            hasPin: _storedPin.isNotEmpty)) {
          _engage();
        }
      }));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        if (!_checking) widget.child,
        if (_checking)
          Positioned.fill(
            child: ColoredBox(color: Theme.of(context).colorScheme.surface),
          ),
        if (_locked)
          Positioned.fill(
            child: _LockScreen(
              storedPin: _storedPin,
              onUnlocked: _disengage,
            ),
          ),
      ],
    );
  }
}

/// The lock face: fingerprint when the device offers one
/// (auto-prompted once per engage), PIN always. A wrong
/// PIN earns a plain error line and a one-second button
/// cooldown — no lockout theatrics.
class _LockScreen extends StatefulWidget {
  const _LockScreen({required this.storedPin, required this.onUnlocked});

  final String storedPin;
  final VoidCallback onUnlocked;

  @override
  State<_LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<_LockScreen> {
  final TextEditingController _pin = TextEditingController();
  String? _error;
  bool _cooling = false;
  bool _bioAvailable = false;

  @override
  void initState() {
    super.initState();
    NativeBridge.biometricAvailable().then((ok) {
      if (!mounted) return;
      setState(() => _bioAvailable = ok);
      if (ok) unawaited(_tryBiometric());
    });
  }

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  Future<void> _tryBiometric() async {
    final result = await NativeBridge.authenticateBiometric();
    if (result == 'ok' && mounted) widget.onUnlocked();
  }

  void _submit() {
    if (verifyPin(_pin.text.trim(), widget.storedPin)) {
      widget.onUnlocked();
      return;
    }
    setState(() {
      _error = 'PIN 不对，再试一次。';
      _cooling = true;
    });
    _pin.clear();
    Future<void>.delayed(const Duration(seconds: 1), () {
      if (mounted) setState(() => _cooling = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const SizedBox(height: 64),
              const Icon(Icons.lock_outline, size: 48),
              const SizedBox(height: 16),
              Text('TuxunAssist 已锁定',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 24),
              if (_bioAvailable)
                FilledButton.icon(
                  onPressed: _tryBiometric,
                  icon: const Icon(Icons.fingerprint),
                  label: const Text('用指纹解锁'),
                ),
              if (_bioAvailable) const SizedBox(height: 16),
              TextField(
                controller: _pin,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 6,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'PIN',
                  counterText: '',
                ),
                onSubmitted: (_) {
                  if (!_cooling) _submit();
                },
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_error!, style: TextStyle(color: scheme.error)),
                ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _cooling ? null : _submit,
                child: const Text('解锁'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
