import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_lock_gate.dart';
import 'app_settings.dart';
import 'countdown_ring.dart';
import 'history.dart';
import 'lan_session.dart';
import 'native_bridge.dart';
import 'scan_report.dart';
import 'security_core.dart';
import 'session_pages.dart';
import 'motion.dart';
import 'settings_page.dart';
import 'shizuku_status.dart';
import 'root_status.dart';

const String kAppVersion = '0.6.411';

void main() {
  runApp(const TuxunAssistApp());
}

/// App theme: official Material 3 with a soft violet seed, tonal surfaces
/// and large-radius shapes (calm Material You feel).
ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF6750A4),
    brightness: Brightness.light,
  );
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    cardTheme: CardTheme(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
      ),
    ),
    dialogTheme: DialogTheme(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
      ),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: <TargetPlatform, PageTransitionsBuilder>{
        TargetPlatform.android: ZoomPageTransitionsBuilder(),
      },
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerHighest.withOpacity(0.45),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: scheme.primary, width: 2),
      ),
    ),
  );
}

/// Simple in-app state shared by the spike pages.
class AppState {
  static bool warningAcknowledged = false;
  static PairingCode? lastPairing;
  static HostPairing? lastHostPairing;
}

/// Whether the app lock (v0.6.207) is currently covering
/// the UI. The host session page reads it to hold two
/// things while locked — the floating bar's stop-menu
/// request (the native freeze already made the session
/// safe; the menu waits for the owner) and the owner
/// alert's popup (the notification and count still land).
/// Session machinery itself never consults it: the lock
/// must not freeze input or pause a session.
final ValueNotifier<bool> appLockEngaged = ValueNotifier<bool>(false);

class TuxunAssistApp extends StatelessWidget {
  const TuxunAssistApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TuxunAssist',
      theme: buildAppTheme(),
      home: const AppLockGate(child: HomePage()),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  bool _shizukuPromptChecked = false;
  bool _navInFlight = false;

  /// One home navigation at a time (v0.6.96): the entries used
  /// to push bare, so a second tap inside the transition
  /// window stacked a second copy of the target page — two
  /// host pages would each open a listener and mint different
  /// pairing codes, two demo pages would fight over the
  /// shared demo state. The flag is set synchronously before
  /// the first await and cleared when the pushed route
  /// returns — the same re-entry shape the join page's
  /// connect flow uses (v0.6.90).
  Future<void> _guardedNav(Future<void> Function() go) async {
    if (_navInFlight) return;
    _navInFlight = true;
    try {
      await go();
    } finally {
      _navInFlight = false;
    }
  }

  /// Newest session across both directions (v0.6.16); null hides
  /// the home latest-session card entirely.
  SessionRecord? _latest;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Keep the shared Shizuku status fresh (v0.6.3) and, after the
    // first frame, offer to connect Shizuku if it is running.
    ShizukuStatusService.instance.refresh();
    RootStatusService.instance.refresh();
    _reloadLatest();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _maybePromptShizuku();
      _checkPendingJoinLink();
    });
  }

  /// A 扫码报号 deep link may have opened the app (v0.6.204):
  /// it only prefills the join page's address — no code, no
  /// auto-connect, exactly like tapping 协助别人 by hand.
  /// Checked after the first frame and on every resume (a
  /// warm app re-surfaced by a link fires onNewIntent, whose
  /// only Dart-visible trace is the resume).
  Future<void> _checkPendingJoinLink() async {
    final ip = joinLinkIp(await NativeBridge.takePendingJoinLink());
    if (ip == null || !mounted) return;
    await _guardedNav(() async {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => JoinPage(initialAddress: ip)),
      );
      _reloadLatest();
    });
  }

  Future<void> _reloadLatest() async {
    final all = await SessionHistory.load();
    if (!mounted) return;
    final next = latestRecord(
      all.where((r) => !r.isGuest).toList(),
      all.where((r) => r.isGuest).toList(),
    );
    if (next != _latest) setState(() => _latest = next);
  }

  /// The 请求协助 entry path (v0.6.16: shared by the hero card and
  /// the latest-session card): fraud warning first when it has not
  /// been acknowledged yet, then the host page.
  Future<void> _openHost() => _guardedNav(() async {
        if (!AppState.warningAcknowledged) {
          final ok = await Navigator.of(context).push<bool>(
            MaterialPageRoute<bool>(builder: (_) => const FraudWarningPage()),
          );
          if (ok != true || !mounted) return;
          AppState.warningAcknowledged = true;
        }
        if (!mounted) return;
        await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const HostPage()),
        );
        _reloadLatest();
      });

  Future<void> _openJoin() => _guardedNav(() async {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const JoinPage()),
        );
        _reloadLatest();
      });

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back in the foreground: statuses may have changed in system
    // settings or in the Shizuku app; re-check proactively.
    if (state == AppLifecycleState.resumed) {
      ShizukuStatusService.instance.refresh();
      RootStatusService.instance.refresh();
      _reloadLatest();
      _checkPendingJoinLink();
    }
  }

  /// Launch prompt (v0.6.3): at most once per process, only when
  /// Shizuku is running but this app is not authorized, and only
  /// when the user left the settings switch on. Never shown during
  /// a session or on any other page.
  Future<void> _maybePromptShizuku() async {
    if (_shizukuPromptChecked) return;
    _shizukuPromptChecked = true;
    await ShizukuStatusService.instance.refresh();
    if (!mounted) return;
    // The trigger set is one pinned decision (v0.6.106): only
    // notAuthorized + the settings switch on asks anything.
    final switchOn = await AppSettings.shizukuPromptOnLaunch();
    if (!shizukuLaunchPromptWanted(
        ShizukuStatusService.instance.status, switchOn)) {
      return;
    }
    if (!mounted) return;
    if (ModalRoute.of(context)?.isCurrent != true) return;
    final connect = await showM3Dialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('检测到 Shizuku 正在运行'),
        content: const Text('连接后，远程点击和按键会更稳。是否现在连接？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('暂不'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('连接'),
          ),
        ],
      ),
    );
    if (connect == true) {
      final code = await NativeBridge.requestShizukuPermission();
      await Future<void>.delayed(const Duration(seconds: 1));
      await ShizukuStatusService.instance.refresh();
      final hint = shizukuRequestHint(code);
      if (hint != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(hint)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset('assets/app_icon.png',
                  width: 30, height: 30, excludeFromSemantics: true),
            ),
            const SizedBox(width: 10),
            const Text('TuxunAssist'),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Entrance(
            key: const ValueKey('homeJoin'),
            delayMs: 0,
            child: _HeroCard(
              icon: Icons.support_agent,
              title: '协助别人',
              subtitle: '看对方屏幕，帮对方操作。',
              background: scheme.primaryContainer,
              foreground: scheme.onPrimaryContainer,
              onTap: _openJoin,
            ),
          ),
          const SizedBox(height: 16),
          Entrance(
            key: const ValueKey('homeHost'),
            delayMs: 60,
            child: _HeroCard(
              icon: Icons.help_outline,
              title: '请求协助',
              subtitle: '让对方看你的屏幕，帮你操作。',
              background: scheme.secondaryContainer,
              foreground: scheme.onSecondaryContainer,
              onTap: _openHost,
            ),
          ),
          if (_latest != null) ...[
            const SizedBox(height: 16),
            Entrance(
              key: const ValueKey('homeLatest'),
              delayMs: 120,
              child: _LatestSessionCard(
                record: _latest!,
                onTap: () => _latest!.isGuest ? _openJoin() : _openHost(),
              ),
            ),
          ],
          const SizedBox(height: 20),
          Entrance(
            key: const ValueKey('homeGroup'),
            delayMs: _latest != null ? 180 : 120,
            child: Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.verified_user),
                    title: const Text('权限检查'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _guardedNav(() async {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) => const PermissionsPage()),
                      );
                    }),
                  ),
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  ListTile(
                    leading: const Icon(Icons.pin),
                    title: const Text('本机配对演示'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _guardedNav(() async {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) => const PairingPage()),
                      );
                    }),
                  ),
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  ListTile(
                    leading: const Icon(Icons.info_outline),
                    title: const Text('关于'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _guardedNav(() async {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) => const AboutPage()),
                      );
                    }),
                  ),
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  ListTile(
                    leading: const Icon(Icons.settings),
                    title: const Text('设置'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _guardedNav(() async {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) => const SettingsPage()),
                      );
                    }),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact latest-session card on the home page (v0.6.16): one
/// row showing the newest record across both directions; tapping
/// goes to the page that owns that direction's history.
class _LatestSessionCard extends StatelessWidget {
  const _LatestSessionCard({required this.record, required this.onTap});

  final SessionRecord record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final r = record;
    return Card(
      child: fadeSwitch(
        context: context,
        ms: 200,
        child: ListTile(
          key: ValueKey('latest:${r.role}:${r.startedUnix}:${r.peerName}'),
          leading: CircleAvatar(
            backgroundColor:
                r.isGuest ? scheme.primaryContainer : scheme.secondaryContainer,
            foregroundColor: r.isGuest
                ? scheme.onPrimaryContainer
                : scheme.onSecondaryContainer,
            child: Icon(r.isGuest ? Icons.support_agent : Icons.help_outline),
          ),
          title: Text(r.peerName),
          subtitle: Text(latestSessionLine(r)),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap,
        ),
      ),
    );
  }
}

class _HeroCard extends StatefulWidget {
  const _HeroCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.background,
    required this.foreground,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color background;
  final Color foreground;
  final VoidCallback onTap;

  @override
  State<_HeroCard> createState() => _HeroCardState();
}

class _HeroCardState extends State<_HeroCard> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? 0.98 : 1.0,
        duration: motionDuration(context, 160),
        curve: _pressed ? kEmphasizedDecelerate : kPressRelease,
        child: Card(
          color: widget.background,
          child: InkWell(
            onTap: () {
              HapticFeedback.lightImpact();
              widget.onTap();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 27,
                    backgroundColor: widget.foreground.withOpacity(0.12),
                    child:
                        Icon(widget.icon, size: 30, color: widget.foreground),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.title,
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(color: widget.foreground),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.subtitle,
                          style: TextStyle(
                              color: widget.foreground.withOpacity(0.85)),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: widget.foreground),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Anti-fraud warning. Cannot be passed without ticking the checkbox;
/// shown before the first request-assist flow.
class FraudWarningPage extends StatefulWidget {
  const FraudWarningPage({super.key});

  @override
  State<FraudWarningPage> createState() => _FraudWarningPageState();
}

class _FraudWarningPageState extends State<FraudWarningPage> {
  bool _checked = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('安全提醒')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: Theme.of(context).colorScheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber, size: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '只把配对码给您认识并信任的人。',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('请牢记这几条：',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  const Text('1. 银行、警察、客服不会让您装协助软件看屏幕，遇到就是诈骗。'),
                  const SizedBox(height: 6),
                  const Text('2. 协助期间不要打开银行和支付软件，不要把短信验证码告诉任何人。'),
                  const SizedBox(height: 6),
                  const Text('3. 输密码、支付、锁屏这类画面会自动变黑，对方看不到。'),
                  const SizedBox(height: 6),
                  const Text('4. 屏幕上方一直会显示“正在共享”，您可以随时点停止，立刻断开。'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: CheckboxListTile(
              value: _checked,
              onChanged: (v) => setState(() => _checked = v ?? false),
              title: const Text('我已看懂上面的提醒，只和可信的人使用'),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _checked ? () => Navigator.of(context).pop(true) : null,
            child: const Text('继续'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
        ],
      ),
    );
  }
}

/// Pairing page: generate a code (assisted side) and verify a code
/// (helper side, local verification demo for the spike).
class PairingPage extends StatefulWidget {
  const PairingPage({super.key});

  @override
  State<PairingPage> createState() => _PairingPageState();
}

class _PairingPageState extends State<PairingPage> {
  final TextEditingController _input = TextEditingController();
  // Flipped once by PairingCountdown when the code expires
  // (v0.6.46); _generate below runs synchronously in initState
  // with a fresh code, so it starts false.
  bool _codeExpired = false;
  String _verifyMessage = '';
  String _fingerprint = '';

  @override
  void initState() {
    super.initState();
    _generate();
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _generate() {
    final pairing = SecurityCore.instance.generatePairing();
    AppState.lastPairing = pairing;
    AppState.lastHostPairing = HostPairing(pairing.code, pairing.expiresAtUnix);
    _fingerprint = SecurityCore.instance.testKeyFingerprint();
    _verifyMessage = '';
    _codeExpired = false;
  }

  // Copy / share mirror the host pairing card (v0.6.17 parity);
  // the demo page has no address, so the share text omits it.
  void _copyCode() {
    final pairing = AppState.lastPairing;
    if (pairing == null) return;
    Clipboard.setData(ClipboardData(text: pairing.code));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('配对码已复制。')),
    );
  }

  void _shareCode() {
    final pairing = AppState.lastPairing;
    if (pairing == null) return;
    NativeBridge.shareText('TuxunAssist 配对码 ${pairing.code}，5 分钟内有效');
  }

  void _verify() {
    final pairing = AppState.lastHostPairing;
    if (pairing == null) return;
    // The demo page verifies with the real HostPairing rules
    // (v0.6.53) — the spike-era AttemptLimiter mirror had no
    // expiry branch, so an expired code still answered 正确
    // here while the real flow rejects it as expired.
    final nowUnix = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final result = pairing.verify(_input.text.trim(), nowUnix);
    setState(() {
      _verifyMessage = switch (result) {
        'ok' => '配对码正确。',
        'wrong' => '配对码不对，还可尝试 ${5 - pairing.attempts} 次。',
        'locked' => '错误次数太多，这个配对码已锁定，请重新生成。',
        'expired' => '配对码已失效，请重新生成。',
        'used' => '这个码已用过，请重新生成。',
        _ => result,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final pairing = AppState.lastPairing;
    final expired = _codeExpired;
    return Scaffold(
      appBar: AppBar(title: const Text('本机配对演示')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.pin),
                      const SizedBox(width: 8),
                      Text('我的配对码',
                          style: Theme.of(context).textTheme.titleMedium),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: AnimatedSwitcher(
                      duration: motionDuration(context, 300),
                      reverseDuration: motionDuration(context, 200),
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: CurvedAnimation(
                            parent: animation, curve: kEmphasizedDecelerate),
                        child: ScaleTransition(
                          scale: Tween<double>(begin: 0.96, end: 1.0).animate(
                              CurvedAnimation(
                                  parent: animation,
                                  curve: kEmphasizedDecelerate)),
                          child: child,
                        ),
                      ),
                      child: Text(
                        expired ? '已过期' : (pairing?.code ?? '------'),
                        key: ValueKey<String>(
                            expired ? 'expired' : (pairing?.code ?? '')),
                        style: Theme.of(context).textTheme.displayMedium,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: expired || pairing == null
                        ? const Text('配对码已失效，请重新生成。')
                        : PairingCountdown(
                            key: ValueKey<int>(pairing.expiresAtUnix),
                            expiresAtUnix: pairing.expiresAtUnix,
                            onExpired: () {
                              // Same stale-countdown guard as the
                              // host card (v0.6.142): a countdown
                              // built for a replaced pairing must
                              // not flip the new code to expired.
                              if (mounted &&
                                  pairingExpiryFlipApplies(
                                      pairing.expiresAtUnix,
                                      AppState
                                          .lastHostPairing?.expiresAtUnix)) {
                                setState(() => _codeExpired = true);
                              }
                            },
                          ),
                  ),
                  const SizedBox(height: 12),
                  // Two deliberate rows, not a Wrap (v0.6.317):
                  // five default buttons flowed 2+3 on a 392dp
                  // phone and 2+2+1 on a 360dp phone. Row 1 is
                  // the code actions, row 2 the display actions.
                  // Style shared with the host card in
                  // session_pages.dart so the pair cannot drift.
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => setState(_generate),
                        style: kPairingActionStyle,
                        icon: const Icon(Icons.refresh, size: 16),
                        label: const Text('重新生成'),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed:
                            expired || pairing == null ? null : _copyCode,
                        style: kPairingActionStyle,
                        icon: const Icon(Icons.content_copy, size: 16),
                        label: const Text('复制'),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed:
                            expired || pairing == null ? null : _shareCode,
                        style: kPairingActionStyle,
                        icon: const Icon(Icons.share, size: 16),
                        label: const Text('分享'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        onPressed: expired || pairing == null
                            ? null
                            : () => showBigCodeDialog(context, pairing.code,
                                expiresAtUnix: pairing.expiresAtUnix),
                        style: kPairingActionStyle,
                        icon: const Icon(Icons.format_size, size: 16),
                        label: const Text('大字'),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: expired || pairing == null
                            ? null
                            : () => speakPairingCode(context, pairing.code),
                        style: kPairingActionStyle,
                        icon: const Icon(Icons.volume_up, size: 16),
                        label: const Text('朗读'),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  Text('安全核心：${SecurityCore.instance.backendName}'),
                  const SizedBox(height: 4),
                  Text('密钥指纹：$_fingerprint'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.keyboard),
                      const SizedBox(width: 8),
                      Text('输入对方的配对码',
                          style: Theme.of(context).textTheme.titleMedium),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _input,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    maxLength: 6,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 20, letterSpacing: 6),
                    textInputAction: TextInputAction.go,
                    onSubmitted: (_) => _verify(),
                    decoration: const InputDecoration(
                      labelText: '6 位配对码',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: _verify,
                    child: const Text('验证'),
                  ),
                  if (_verifyMessage.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(_verifyMessage),
                  ],
                  const SizedBox(height: 8),
                  const Text('本机演示：输入上面的码试一次。'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Permissions page: capture + accessibility status and spike tests.
class PermissionsPage extends StatefulWidget {
  const PermissionsPage({super.key});

  @override
  State<PermissionsPage> createState() => _PermissionsPageState();
}

class _PermissionsPageState extends State<PermissionsPage>
    with WidgetsBindingObserver {
  bool _captureRunning = false;
  bool _captureBusy = false;
  int _frames = 0;
  bool _a11yEnabled = false;
  bool _overlay = false;
  bool _battery = false;
  bool _usage = false;
  bool _notifications = false;
  bool _nearby = false;
  bool _camera = false;
  String _shizuku = 'unavailable';
  String _root = 'unavailable';
  String _message = '';
  // First-load gate (v0.6.178): every status field above defaults
  // to the NOT-granted face, so until the first _refresh lands the
  // page would assert facts that may all be wrong. The body shows
  // a checking face instead; later refreshes update in place.
  bool _loaded = false;
  Timer? _capturePoll;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Shizuku status is shared app-wide (v0.6.3): follow the service
    // and refresh it on entry instead of caching a private copy.
    _shizuku = ShizukuStatusService.instance.status;
    ShizukuStatusService.instance.addListener(_onShizukuChanged);
    _root = RootStatusService.instance.status;
    RootStatusService.instance.addListener(_onRootChanged);
    _refresh();
    // Keep the capture card live while a verification capture
    // runs (v0.6.95): it can also stop away from this page
    // (notification / floating bar / system revoke), and the
    // full-refresh triggers never fire for that.
    _capturePoll =
        Timer.periodic(const Duration(seconds: 2), (_) => _pollCapture());
  }

  @override
  void dispose() {
    _capturePoll?.cancel();
    ShizukuStatusService.instance.removeListener(_onShizukuChanged);
    RootStatusService.instance.removeListener(_onRootChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// The capture card's own tick (v0.6.95): one bridge read
  /// every 2 s, only while capture is running, applied only
  /// on change — the pairing pages' poll discipline. Idle
  /// ticks cost one boolean check.
  Future<void> _pollCapture() async {
    if (!_captureRunning || !mounted) return;
    final status = await NativeBridge.captureStatus();
    if (!mounted) return;
    final running = status['running'] == true;
    final frames = bridgeMapInt(status, 'frames');
    if (running == _captureRunning && frames == _frames) return;
    setState(() {
      _captureRunning = running;
      _frames = frames;
    });
  }

  /// Start the permissions-page capture check (v0.6.103):
  /// the second capture-start caller in the app, held to
  /// the same rules as the session page's start (v0.6.68).
  /// The busy flag is set synchronously so a double tap
  /// cannot run two flows (the second one's native busy
  /// rejection used to land as a false '启动失败' over a
  /// capture that was in fact running); a page left during
  /// the awaits never asks for consent at all, and a grant
  /// that lands after the page is gone stops the capture
  /// nobody is watching instead of orphaning it.
  Future<void> _startCaptureCheck() async {
    if (_captureBusy) return;
    setState(() => _captureBusy = true);
    try {
      await NativeBridge.setStreamWidth(await AppSettings.streamWidth());
      if (!mounted) return;
      final ok = await NativeBridge.requestCapture();
      if (!mounted) {
        if (ok) await NativeBridge.stopCapture();
        return;
      }
      setState(() {
        _message = ok ? '采集已启动。' : '未同意或启动失败。';
      });
      await _refresh();
    } finally {
      if (mounted) setState(() => _captureBusy = false);
    }
  }

  void _onShizukuChanged() {
    if (mounted) {
      setState(() => _shizuku = ShizukuStatusService.instance.status);
    }
  }

  void _onRootChanged() {
    if (mounted) {
      setState(() => _root = RootStatusService.instance.status);
    }
  }

  /// One-tap special-permission grant via a fixed root command.
  Future<void> _rootGrant(String which) async {
    final ok = await NativeBridge.rootGrantSpecial(which);
    await _refresh();
    if (!mounted) return;
    setState(() {
      _message = ok ? '已用 Root 开启。' : '没开成功，再试一次。';
    });
  }

  Future<void> _startShizukuViaRoot() async {
    final ok = await NativeBridge.startShizukuViaRoot();
    await ShizukuStatusService.instance.refresh();
    await _refresh();
    if (!mounted) return;
    if (!ok) {
      setState(() {
        _message = '没启动成功，可能和 Shizuku 版本有关。';
      });
    }
  }

  /// Opens the Shizuku app so the user can start it there
  /// (v0.6.11). Coming back re-reads every status via the
  /// lifecycle refresh, so nothing else is needed on success.
  Future<void> _openShizuku() async {
    final ok = await NativeBridge.openShizukuApp();
    if (!mounted) return;
    if (!ok) {
      setState(() {
        _message = '没能打开 Shizuku，可能没有安装。';
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back from a system settings page: re-read every status.
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    try {
      final status = await NativeBridge.captureStatus();
      final a11y = await NativeBridge.accessibilityEnabled();
      final overlay = await NativeBridge.overlayGranted();
      final battery = await NativeBridge.batteryOptIgnored();
      final usage = await NativeBridge.usageAccessGranted();
      final notifications = await NativeBridge.notificationsEnabled();
      final nearby = await NativeBridge.nearbyGranted();
      final camera = await NativeBridge.cameraGranted();
      await ShizukuStatusService.instance.refresh();
      await RootStatusService.instance.refresh();
      if (!mounted) return;
      setState(() {
        _captureRunning = status['running'] == true;
        _frames = bridgeMapInt(status, 'frames');
        _a11yEnabled = a11y;
        _overlay = overlay;
        _battery = battery;
        _usage = usage;
        _notifications = notifications;
        _nearby = nearby;
        _camera = camera;
        _shizuku = ShizukuStatusService.instance.status;
        _root = RootStatusService.instance.status;
        _loaded = true;
      });
    } finally {
      // A failed read must not spin the checking face forever
      // (v0.6.178): fall through to the default rows, which is
      // the same face a failed refresh showed before the gate.
      if (mounted && !_loaded) setState(() => _loaded = true);
    }
  }

  /// Group header for the two permission sections (v0.6.3).
  Widget _sectionHeader(String title, String note) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          Text(note, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }

  Widget _specialRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool granted,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          fadeSwitch(
            context: context,
            ms: 200,
            child: Text(
              granted ? '已开启' : '未开启',
              key: ValueKey<bool>(granted),
              style: TextStyle(
                color: granted
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).colorScheme.error,
              ),
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('权限检查'),
        actions: [
          IconButton(
              onPressed: _refresh,
              tooltip: '刷新状态',
              icon: const Icon(Icons.refresh)),
        ],
      ),
      body: !_loaded
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 12),
                  Text('正在检查权限…'),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _sectionHeader('必要权限', '不开，核心功能用不了。'),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.screen_share),
                            const SizedBox(width: 8),
                            Text('投屏',
                                style: Theme.of(context).textTheme.titleMedium),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(_captureRunning
                            ? '采集中，已采集 $_frames 帧。'
                            : '未开始，开始时系统会弹窗确认。'),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          children: [
                            FilledButton(
                              onPressed:
                                  _captureBusy ? null : _startCaptureCheck,
                              child: const Text('开始投屏验证'),
                            ),
                            OutlinedButton(
                              onPressed: () async {
                                await NativeBridge.stopCapture();
                                await _refresh();
                              },
                              child: const Text('停止'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.accessibility),
                            const SizedBox(width: 8),
                            Text('无障碍',
                                style: Theme.of(context).textTheme.titleMedium),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(_a11yEnabled ? '已开启。' : '未开启，对方只能看不能操作。'),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          children: [
                            FilledButton(
                              onPressed: () async {
                                await NativeBridge.openAccessibilitySettings();
                              },
                              child: const Text('打开无障碍设置'),
                            ),
                            OutlinedButton(
                              onPressed: _a11yEnabled
                                  ? () async {
                                      final ok = await NativeBridge.testTap();
                                      // The page's one post-await
                                      // setState that lacked the
                                      // mounted guard every sibling
                                      // handler has (v0.6.163): leave
                                      // during the platform round-trip
                                      // and the result landed on a
                                      // disposed State.
                                      if (!mounted) return;
                                      setState(() {
                                        _message =
                                            ok ? '测试点击已发送。' : '测试点击发送失败。';
                                      });
                                    }
                                  : null,
                              child: const Text('发送测试点击'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 8),
                      _specialRow(
                        icon: Icons.notifications_outlined,
                        title: '通知',
                        subtitle: '会话提示和停止通知。',
                        granted: _notifications,
                        onTap: () async {
                          await NativeBridge.openNotificationSettings();
                        },
                      ),
                      const Divider(height: 1, indent: 16, endIndent: 16),
                      _specialRow(
                        icon: Icons.wifi_find,
                        title: '附近设备',
                        subtitle: '发现局域网里的对方设备。',
                        granted: _nearby,
                        onTap: () async {
                          await NativeBridge.openAppSettings();
                        },
                      ),
                      const Divider(height: 1, indent: 16, endIndent: 16),
                      _specialRow(
                        icon: Icons.photo_camera_outlined,
                        title: '相机',
                        subtitle: '扫码连接时用。',
                        granted: _camera,
                        onTap: () async {
                          await NativeBridge.openAppSettings();
                        },
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                _sectionHeader('可选增强', '不开也能用，开了更稳。'),
                Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                        child: Row(
                          children: [
                            const Icon(Icons.bolt_outlined),
                            const SizedBox(width: 8),
                            Text('Shizuku 增强',
                                style: Theme.of(context).textTheme.titleMedium),
                          ],
                        ),
                      ),
                      ListTile(
                        title: const Text('注入方式'),
                        subtitle: const Text('不开也能用，授权后走系统级注入。'),
                        trailing: _shizuku == 'notAuthorized'
                            ? FilledButton.tonal(
                                onPressed: () async {
                                  final messenger =
                                      ScaffoldMessenger.of(context);
                                  final code = await NativeBridge
                                      .requestShizukuPermission();
                                  await Future<void>.delayed(
                                      const Duration(seconds: 1));
                                  await _refresh();
                                  final hint = shizukuRequestHint(code);
                                  if (hint != null) {
                                    messenger.showSnackBar(
                                      SnackBar(content: Text(hint)),
                                    );
                                  }
                                },
                                child: const Text('请求授权'),
                              )
                            : fadeSwitch(
                                context: context,
                                ms: 200,
                                child: Text(
                                  shizukuStatusLabel(_shizuku),
                                  key: ValueKey<String>(_shizuku),
                                  style: TextStyle(
                                    color: _shizuku == 'authorized'
                                        ? Theme.of(context).colorScheme.primary
                                        : Theme.of(context).colorScheme.outline,
                                  ),
                                ),
                              ),
                      ),
                      if (shizukuShowOpenApp(_shizuku))
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              OutlinedButton(
                                onPressed: _openShizuku,
                                child: const Text('打开 Shizuku'),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                        child: Row(
                          children: [
                            const Icon(Icons.security_outlined),
                            const SizedBox(width: 8),
                            Text('Root 增强',
                                style: Theme.of(context).textTheme.titleMedium),
                          ],
                        ),
                      ),
                      ListTile(
                        title: const Text('Root 注入'),
                        subtitle: const Text('不开也能用，授权后走 Root 注入。'),
                        trailing: _root == 'notAuthorized'
                            ? FilledButton.tonal(
                                onPressed: () async {
                                  await NativeBridge.requestRootAccess();
                                  await RootStatusService.instance.refresh();
                                  await _refresh();
                                },
                                child: const Text('请求授权'),
                              )
                            : fadeSwitch(
                                context: context,
                                ms: 200,
                                child: Text(
                                  rootStatusLabel(_root),
                                  key: ValueKey<String>('root-$_root'),
                                  style: TextStyle(
                                    color: _root == 'authorized'
                                        ? Theme.of(context).colorScheme.primary
                                        : Theme.of(context).colorScheme.outline,
                                  ),
                                ),
                              ),
                      ),
                      if (_root == 'authorized')
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (!_overlay)
                                OutlinedButton(
                                  onPressed: () => _rootGrant('overlay'),
                                  child: const Text('一键开悬浮窗'),
                                ),
                              if (!_usage)
                                OutlinedButton(
                                  onPressed: () => _rootGrant('usage'),
                                  child: const Text('一键开使用情况'),
                                ),
                              if (!_battery)
                                OutlinedButton(
                                  onPressed: () => _rootGrant('battery'),
                                  child: const Text('电池白名单'),
                                ),
                              if (_shizuku == 'notRunning')
                                OutlinedButton(
                                  onPressed: _startShizukuViaRoot,
                                  child: const Text('用 Root 启动 Shizuku'),
                                ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 8),
                      _specialRow(
                        icon: Icons.layers_outlined,
                        title: '悬浮窗',
                        subtitle: '不开也能用，开了多一个悬浮停止条。',
                        granted: _overlay,
                        onTap: () async {
                          await NativeBridge.openOverlaySettings();
                        },
                      ),
                      const Divider(height: 1, indent: 16, endIndent: 16),
                      _specialRow(
                        icon: Icons.battery_saver_outlined,
                        title: '忽略电池优化',
                        subtitle: '不开也能用，开了会话更不易被中断。',
                        granted: _battery,
                        onTap: () async {
                          await NativeBridge.openBatterySettings();
                        },
                      ),
                      const Divider(height: 1, indent: 16, endIndent: 16),
                      _specialRow(
                        icon: Icons.visibility_outlined,
                        title: '使用情况访问',
                        subtitle: '不开也能用，开了敏感应用自动暂停。',
                        granted: _usage,
                        onTap: () async {
                          await NativeBridge.openUsageSettings();
                        },
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
                AnimatedSize(
                  duration: motionDuration(context, 300),
                  curve: kEmphasizedDecelerate,
                  child: _message.isEmpty
                      ? const SizedBox.shrink()
                      : Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: fadeSwitch(
                                  context: context,
                                  ms: 200,
                                  child: Text(
                                    _message,
                                    key: ValueKey<String>(_message),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                ),
              ],
            ),
    );
  }
}

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('关于')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('TuxunAssist',
                      style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 4),
                  const Text('版本 $kAppVersion'),
                  const SizedBox(height: 8),
                  const Text('局域网同屏协助：双方同意后才能看屏幕、帮操作。画面加密直传，不经过服务器。'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('防滥用设计', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  const Text('• 配对码 5 分钟过期、只能用一次、输错 5 次锁定。'),
                  const SizedBox(height: 6),
                  const Text('• 每次共享都要系统弹窗同意，不能后台偷开。'),
                  const SizedBox(height: 6),
                  const Text('• 共享时有常驻通知，被协助的一方随时可以断开。'),
                  const SizedBox(height: 6),
                  const Text('• 输密码、支付等敏感画面会自动变黑。'),
                  const SizedBox(height: 6),
                  const Text('• 无账号、不录制、画面不经过任何服务器。'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Card(
            child: ListTile(
              leading: Icon(Icons.code),
              title: Text('开源许可'),
              subtitle: Text('GPLv3'),
            ),
          ),
        ],
      ),
    );
  }
}
