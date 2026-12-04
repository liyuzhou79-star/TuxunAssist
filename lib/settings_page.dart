import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_lock.dart';
import 'app_settings.dart';
import 'hidden_apps_page.dart';
import 'history.dart';
import 'lan_session.dart';
import 'main.dart';
import 'motion.dart';
import 'native_bridge.dart';
import 'security_core.dart';
import 'shizuku_status.dart';
import 'root_status.dart';

/// Settings page. Only settings that change real behaviour live here.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage>
    with WidgetsBindingObserver {
  String _shizuku = 'unavailable';
  String _root = 'unavailable';

  final TextEditingController _nameInput = TextEditingController();
  String _systemName = '';
  bool _loaded = false;
  int _streamWidth = 540;
  bool _keepOn = false;
  bool _shizukuPrompt = true;
  bool _appLock = false;
  bool _bioAvailable = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    // Shizuku status comes from the shared service (v0.6.3):
    // refresh on entry, then follow every change while open.
    _shizuku = ShizukuStatusService.instance.status;
    ShizukuStatusService.instance.addListener(_onShizukuChanged);
    ShizukuStatusService.instance.refresh();
    _root = RootStatusService.instance.status;
    RootStatusService.instance.addListener(_onRootChanged);
    RootStatusService.instance.refresh();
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

  Future<void> _load() async {
    final custom = await AppSettings.deviceName();
    final system = await NativeBridge.deviceName();
    final width = await AppSettings.streamWidth();
    final keepOn = await AppSettings.keepScreenOn();
    final prompt = await AppSettings.shizukuPromptOnLaunch();
    final appLock = await AppSettings.appLockEnabled();
    final bio = await NativeBridge.biometricAvailable();
    if (!mounted) return;
    setState(() {
      _nameInput.text = custom;
      _systemName = system;
      _streamWidth = width;
      _keepOn = keepOn;
      _shizukuPrompt = prompt;
      _appLock = appLock;
      _bioAvailable = bio;
      _loaded = true;
    });
  }

  /// The app-lock switch (v0.6.207). Turning it ON with no
  /// PIN set runs the set-PIN flow first (two entries,
  /// must match; a mismatch or a cancel leaves the switch
  /// off and stores nothing). Turning it OFF requires one
  /// unlock — fingerprint when available, else the PIN —
  /// so a borrowed phone cannot quietly disarm the lock.
  Future<void> _toggleAppLock(bool value) async {
    HapticFeedback.selectionClick();
    if (value) {
      final existing = await AppSettings.appLockPin();
      if (existing.isEmpty) {
        final pin = await _promptNewPin();
        if (pin == null || !mounted) return;
        await AppSettings.setAppLockPin(pinHash(pin, newPinSalt()));
      }
      await AppSettings.setAppLockEnabled(true);
      if (mounted) setState(() => _appLock = true);
    } else {
      final ok = await _verifyOwner();
      if (ok != true || !mounted) return;
      await AppSettings.setAppLockEnabled(false);
      if (mounted) setState(() => _appLock = false);
    }
  }

  /// Set-PIN dialog (v0.6.207): returns the agreed PIN, or
  /// null on cancel / mismatch (the mismatch shows its
  /// line inside the dialog and keeps it open once; a
  /// second mismatch cancels).
  Future<String?> _promptNewPin() async {
    final first = TextEditingController();
    final second = TextEditingController();
    var mismatch = false;
    final result = await showM3Dialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          scrollable: true,
          title: const Text('设置 PIN'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('忘了 PIN 只能清应用数据重设。'),
              const SizedBox(height: 12),
              TextField(
                controller: first,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 6,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: '新 PIN（4–6 位）',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: second,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 6,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: '再输一次',
                  counterText: '',
                ),
              ),
              fadeSwitch(
                context: ctx,
                ms: 200,
                child: mismatch
                    ? const Padding(
                        key: ValueKey('mismatch'),
                        padding: EdgeInsets.only(top: 8),
                        child: Text('两次输入不一致。'),
                      )
                    : const SizedBox(key: ValueKey('no-mismatch')),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () {
                final a = first.text.trim();
                final b = second.text.trim();
                if (a.length >= 4 && a == b) {
                  Navigator.of(ctx).pop(a);
                } else if (!mismatch) {
                  setDialogState(() => mismatch = true);
                } else {
                  Navigator.of(ctx).pop();
                }
              },
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
    first.dispose();
    second.dispose();
    return result;
  }

  /// One owner verification (v0.6.207): fingerprint first
  /// when the device offers it; a cancel falls back to the
  /// PIN dialog. Returns true only on a pass.
  Future<bool?> _verifyOwner() async {
    if (_bioAvailable) {
      final r = await NativeBridge.authenticateBiometric();
      if (r == 'ok') return true;
      if (r == 'unavailable') {
        // fall through to the PIN
      } else {
        return false; // cancelled: not a pass, no PIN prompt
      }
    }
    if (!mounted) return false;
    final pin = TextEditingController();
    var wrong = false;
    final stored = await AppSettings.appLockPin();
    if (!mounted) return false;
    final result = await showM3Dialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          scrollable: true,
          title: const Text('输入 PIN'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: pin,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 6,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'PIN',
                  counterText: '',
                ),
              ),
              fadeSwitch(
                context: ctx,
                ms: 200,
                child: wrong
                    ? const Padding(
                        key: ValueKey('wrong'),
                        padding: EdgeInsets.only(top: 8),
                        child: Text('PIN 不对。'),
                      )
                    : const SizedBox(key: ValueKey('no-wrong')),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () {
                if (verifyPin(pin.text.trim(), stored)) {
                  Navigator.of(ctx).pop(true);
                } else if (!wrong) {
                  setDialogState(() => wrong = true);
                } else {
                  Navigator.of(ctx).pop(false);
                }
              },
              child: const Text('确认'),
            ),
          ],
        ),
      ),
    );
    pin.dispose();
    return result;
  }

  /// The name card's one save path (v0.6.175): the 保存
  /// button and the keyboard's done key both land here —
  /// before, the field's action key was dead and only
  /// the button saved.
  Future<void> _saveName() async {
    await AppSettings.setDeviceName(_nameInput.text);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已保存。')),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ShizukuStatusService.instance.removeListener(_onShizukuChanged);
    RootStatusService.instance.removeListener(_onRootChanged);
    _nameInput.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // Resume re-reads (v0.6.157): this page was the one
    // status-displaying page with no resume trigger, so two
    // externally-mutable values went stale behind it — the
    // system device name (renamed in system settings; the
    // name row's hint kept the page-entry value, the cache
    // v0.6.94 recorded as out of scope when it fixed the
    // diagnostics line) and the Shizuku / Root service
    // states (authorized in their own apps; nothing ever
    // refreshed the services, so the tier row stood still
    // until the page was re-entered). Both are display-only
    // (effective values are read fresh at use, v0.6.98),
    // but a stale display is the v0.6.29 family. The four
    // stored settings need no resume read: this page is
    // their only writer (v0.6.98).
    _refreshSystemName();
    ShizukuStatusService.instance.refresh();
    RootStatusService.instance.refresh();
  }

  Future<void> _refreshSystemName() async {
    final system = await NativeBridge.deviceName();
    if (mounted && system != _systemName) {
      setState(() => _systemName = system);
    }
  }

  /// Copy a plain-text status snapshot for troubleshooting
  /// (v0.5.8). Own-device state only: no pairing codes, no keys,
  /// nothing about other devices. Fetched fresh at tap time.
  Future<void> _copyDiagnostics() async {
    // The system name is read fresh too (v0.6.94): it used
    // to come from _systemName, the page-entry load, so a
    // rename in system settings while this page stayed
    // open left the snapshot's name line stale — the one
    // cached value in a snapshot whose contract is
    // fresh-at-tap. The fallback chain is unchanged
    // (custom name wins, else the system name).
    final name =
        await AppSettings.effectiveDeviceName(await NativeBridge.deviceName());
    final ip = await NativeBridge.localIp();
    final a11y = await NativeBridge.accessibilityEnabled();
    // The six permission states the permissions page tracks
    // (v0.6.34), read fresh like everything else here: they
    // answer the three most common support questions (no
    // floating stop bar -> overlay; session dies in the
    // background -> battery whitelist; payment apps do not
    // auto-pause -> usage access).
    final notifications = await NativeBridge.notificationsEnabled();
    final nearby = await NativeBridge.nearbyGranted();
    final camera = await NativeBridge.cameraGranted();
    final overlay = await NativeBridge.overlayGranted();
    final battery = await NativeBridge.batteryOptIgnored();
    final usage = await NativeBridge.usageAccessGranted();
    await ShizukuStatusService.instance.refresh();
    await RootStatusService.instance.refresh();
    final nsd = await NativeBridge.nsdStatus();
    // The phone's own capture-service state (v0.6.86): same
    // own-device class as the permission / NSD lines above.
    final capture = await NativeBridge.captureStatus();
    // Record counts only (v0.6.10): how many sessions each way,
    // no peer names or times — still own-device state only.
    final history = await SessionHistory.load();
    final hostCount = history.where((r) => !r.isGuest).length;
    final guestCount = history.where((r) => r.isGuest).length;
    // The user's own session settings (v0.6.27), read fresh
    // like everything else in this snapshot.
    final widthNow = await AppSettings.streamWidth();
    final keepOnNow = await AppSettings.keepScreenOn();
    final promptNow = await AppSettings.shizukuPromptOnLaunch();
    final lines = <String>[
      'TuxunAssist 诊断信息',
      '版本：$kAppVersion',
      '本机名称：$name',
      '局域网地址：${ip ?? '无'}',
      '无障碍：${a11y ? '已开启' : '未开启'}',
      '通知：${notifications ? '已开启' : '未开启'}',
      '附近设备：${nearby ? '已开启' : '未开启'}',
      '相机：${camera ? '已开启' : '未开启'}',
      '悬浮窗：${overlay ? '已开启' : '未开启'}',
      '忽略电池优化：${battery ? '已开启' : '未开启'}',
      '使用情况访问：${usage ? '已开启' : '未开启'}',
      'Shizuku：${shizukuStatusLabel(ShizukuStatusService.instance.status)}',
      'Root：${rootStatusLabel(RootStatusService.instance.status)}',
      '注入档位：${effectiveTierLabel(RootStatusService.instance.status, ShizukuStatusService.instance.status)}',
      '广播状态：${nsd['hostState'] ?? '未知'}',
      '广播错误码：${nsd['hostError'] ?? '无'}',
      '发现状态：${nsd['discoveryState'] ?? '未知'}',
      '发现错误码：${nsd['discoveryError'] ?? '无'}',
      // The last join-page connect failure kind (v0.6.353):
      // process-memory only, kind only — never a peer name,
      // address or time — so it stays own-device state.
      '上次连接失败：${LastConnectFailure.label ?? '无'}',
      '抓屏服务：${capture['running'] == true ? '运行中' : '未运行'}',
      '抓屏帧数：${capture['frames'] ?? 0}',
      '上次停止原因：${captureStopReasonLabel(capture['stopReason'])}',
      '画面清晰度：${AppSettings.streamQualityLabel(widthNow)}',
      '会话时保持屏幕常亮：${keepOnNow ? '已开启' : '未开启'}',
      '启动时提醒连接 Shizuku：${promptNow ? '已开启' : '未开启'}',
      '协助记录：被协助 $hostCount 条 · 协助别人 $guestCount 条',
      '安全核心：${SecurityCore.instance.backendName}',
    ];
    await Clipboard.setData(ClipboardData(text: lines.join('\n')));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('诊断信息已复制。')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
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
                      const Icon(Icons.badge_outlined),
                      const SizedBox(width: 8),
                      Text('本机名称',
                          style: Theme.of(context).textTheme.titleMedium),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text('对方看到的这台手机的名字。'),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _nameInput,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _saveName(),
                    decoration: InputDecoration(
                      labelText: '名称',
                      hintText: _loaded ? '留空则用系统名（$_systemName）' : '',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton(
                      onPressed: _saveName,
                      child: const Text('保存'),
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
                  Row(
                    children: [
                      const Icon(Icons.high_quality_outlined),
                      const SizedBox(width: 8),
                      Text('画面清晰度',
                          style: Theme.of(context).textTheme.titleMedium),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text('越清晰流量越大，下次共享生效。'),
                  const SizedBox(height: 12),
                  SegmentedButton<int>(
                    segments: const <ButtonSegment<int>>[
                      ButtonSegment<int>(value: 480, label: Text('流畅')),
                      ButtonSegment<int>(value: 540, label: Text('标准')),
                      ButtonSegment<int>(value: 720, label: Text('清晰')),
                    ],
                    selected: <int>{_streamWidth},
                    onSelectionChanged: (selection) async {
                      HapticFeedback.selectionClick();
                      final value = selection.first;
                      setState(() => _streamWidth = value);
                      await AppSettings.setStreamWidth(value);
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.lightbulb_outline),
                  title: const Text('会话时保持屏幕常亮'),
                  subtitle: const Text('会话时屏幕不自动熄灭。'),
                  value: _keepOn,
                  onChanged: (value) async {
                    HapticFeedback.selectionClick();
                    setState(() => _keepOn = value);
                    await AppSettings.setKeepScreenOn(value);
                  },
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.bolt_outlined),
                  title: const Text('注入方式'),
                  subtitle: Text('当前档位：${effectiveTierLabel(_root, _shizuku)}'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const PermissionsPage()),
                  ),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.visibility_off_outlined),
                  title: const Text('协助时不可见的应用'),
                  subtitle: const Text('名单内的应用不出现在共享画面里。'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const HiddenAppsPage()),
                  ),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                SwitchListTile(
                  secondary: const Icon(Icons.lock_outline),
                  title: const Text('应用锁'),
                  subtitle: Text(
                      _bioAvailable ? '打开应用要先用指纹或 PIN 解锁。' : '打开应用要先用 PIN 解锁。'),
                  value: _appLock,
                  onChanged: _toggleAppLock,
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                SwitchListTile(
                  secondary: const Icon(Icons.notifications_outlined),
                  title: const Text('启动时提醒连接 Shizuku'),
                  subtitle: const Text('检测到 Shizuku 在运行时问一句。'),
                  value: _shizukuPrompt,
                  onChanged: (value) async {
                    HapticFeedback.selectionClick();
                    setState(() => _shizukuPrompt = value);
                    await AppSettings.setShizukuPromptOnLaunch(value);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.content_copy_outlined),
              title: const Text('复制诊断信息'),
              subtitle: const Text('连不上时，把它发给懂的人看。'),
              trailing: const Icon(Icons.chevron_right),
              onTap: _copyDiagnostics,
            ),
          ),
        ],
      ),
    );
  }
}
