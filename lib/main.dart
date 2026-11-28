import 'dart:async';

import 'package:flutter/material.dart';

import 'native_bridge.dart';
import 'security_core.dart';
import 'session_pages.dart';

void main() {
  runApp(const TuxunAssistApp());
}

/// Simple in-app state shared by the spike pages.
class AppState {
  static bool warningAcknowledged = false;
  static PairingCode? lastPairing;
  static AttemptLimiter? lastLimiter;
}

class TuxunAssistApp extends StatelessWidget {
  const TuxunAssistApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TuxunAssist',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('TuxunAssist')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(Icons.screen_share, size: 40),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('同屏协助',
                            style: Theme.of(context).textTheme.titleLarge),
                        const SizedBox(height: 4),
                        const Text('同一局域网内，双方都同意后，才能共享屏幕并协助操作。'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _BigActionCard(
            icon: Icons.support_agent,
            title: '协助别人',
            subtitle: '找到同一局域网内的设备，输入对方的配对码或扫码，查看对方屏幕并协助操作。',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const JoinPage()),
            ),
          ),
          const SizedBox(height: 12),
          _BigActionCard(
            icon: Icons.help_outline,
            title: '请求协助',
            subtitle: '生成配对码或二维码给可信的人，对方点“同意”后才能看你的屏幕并帮你操作。',
            onTap: () async {
              if (!AppState.warningAcknowledged) {
                final ok = await Navigator.of(context).push<bool>(
                  MaterialPageRoute<bool>(
                      builder: (_) => const FraudWarningPage()),
                );
                if (ok != true || !context.mounted) return;
                AppState.warningAcknowledged = true;
              }
              if (!context.mounted) return;
              await Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const HostPage()),
              );
            },
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.verified_user),
                  title: const Text('权限检查'),
                  subtitle: const Text('查看投屏和无障碍权限状态，并做验证测试。'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const PermissionsPage()),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.pin),
                  title: const Text('本机配对演示'),
                  subtitle: const Text('在这一台手机上演示配对码生成、验证和防猜锁定。'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const PairingPage()),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: const Text('关于'),
                  subtitle: const Text('版本、防滥用说明和开源许可。'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const AboutPage()),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BigActionCard extends StatelessWidget {
  const _BigActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Icon(icon, size: 44),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 4),
                    Text(subtitle),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios),
            ],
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
            child: const Padding(
              padding: EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(Icons.warning_amber, size: 36),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '只把配对码给您认识并信任的人。',
                      style: TextStyle(fontSize: 16),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('请牢记这几条：', style: TextStyle(fontSize: 16)),
                  SizedBox(height: 8),
                  Text('1. 银行、警察、客服不会让您装协助软件看屏幕，遇到就是诈骗。'),
                  SizedBox(height: 6),
                  Text('2. 协助期间不要打开银行和支付软件，不要把短信验证码告诉任何人。'),
                  SizedBox(height: 6),
                  Text('3. 输密码、支付、锁屏这类画面会自动变黑，对方看不到。'),
                  SizedBox(height: 6),
                  Text('4. 屏幕上方一直会显示“正在共享”，您可以随时点停止，立刻断开。'),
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
            onPressed: _checked
                ? () => Navigator.of(context).pop(true)
                : null,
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
  Timer? _timer;
  String _verifyMessage = '';
  String _fingerprint = '';

  @override
  void initState() {
    super.initState();
    _generate();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _input.dispose();
    super.dispose();
  }

  void _generate() {
    final pairing = SecurityCore.instance.generatePairing();
    AppState.lastPairing = pairing;
    AppState.lastLimiter = AttemptLimiter(pairing.code);
    _fingerprint = SecurityCore.instance.testKeyFingerprint();
    _verifyMessage = '';
  }

  void _verify() {
    final limiter = AppState.lastLimiter;
    if (limiter == null) return;
    final result = limiter.verify(_input.text.trim());
    setState(() {
      _verifyMessage = switch (result) {
        'ok' => '配对码正确（本机演示验证通过）。',
        'wrong' => '配对码不对，还可尝试 ${5 - limiter.attempts} 次。',
        'locked' => '错误次数太多，这个配对码已锁定，请重新生成。',
        'used' => '这个配对码已经用过了，请重新生成。',
        _ => result,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final pairing = AppState.lastPairing;
    final left = pairing?.secondsLeft ?? 0;
    final expired = left <= 0;
    return Scaffold(
      appBar: AppBar(title: const Text('配对')),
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
                    child: Text(
                      expired ? '已过期' : (pairing?.code ?? '------'),
                      style: Theme.of(context).textTheme.displayMedium,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Text(expired
                        ? '配对码已失效，请重新生成。'
                        : '有效期还剩 $left 秒，只能使用一次。'),
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: OutlinedButton.icon(
                      onPressed: () => setState(_generate),
                      icon: const Icon(Icons.refresh),
                      label: const Text('重新生成'),
                    ),
                  ),
                  const Divider(height: 24),
                  Text('安全核心：${SecurityCore.instance.backendName}'),
                  const SizedBox(height: 4),
                  Text('会话密钥指纹（验证用）：$_fingerprint'),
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
                    maxLength: 6,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      labelText: '6 位配对码',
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
                  const Text('本机演示：在同一台手机上输入上面生成的配对码即可演示验证和防猜锁定；真正的跨手机协助请从首页进入。'),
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

class _PermissionsPageState extends State<PermissionsPage> {
  bool _captureRunning = false;
  int _frames = 0;
  bool _a11yEnabled = false;
  String _message = '';

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final status = await NativeBridge.captureStatus();
    final a11y = await NativeBridge.accessibilityEnabled();
    if (!mounted) return;
    setState(() {
      _captureRunning = status['running'] == true;
      _frames = (status['frames'] as num?)?.toInt() ?? 0;
      _a11yEnabled = a11y;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('权限检查'),
        actions: [
          IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh)),
        ],
      ),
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
                      const Icon(Icons.screen_share),
                      const SizedBox(width: 8),
                      Text('投屏',
                          style: Theme.of(context).textTheme.titleMedium),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(_captureRunning
                      ? '状态：正在采集，已采集 $_frames 帧。'
                      : '状态：未开始。每次开始时系统都会弹窗请您同意。'),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      FilledButton(
                        onPressed: () async {
                          final ok = await NativeBridge.requestCapture();
                          setState(() {
                            _message =
                                ok ? '已同意投屏，采集服务已启动。' : '未同意投屏或启动失败。';
                          });
                          await _refresh();
                        },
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
                  Text(_a11yEnabled
                      ? '状态：已开启，可以发送协助操作。'
                      : '状态：未开启。开启后协助方才能点击和滑动您的屏幕。'),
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
                                setState(() {
                                  _message = ok
                                      ? '测试点击已发送（屏幕中央）。'
                                      : '测试点击发送失败。';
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
          if (_message.isNotEmpty) ...[
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(_message),
              ),
            ),
          ],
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
                  const Text('版本 0.1.1'),
                  const SizedBox(height: 8),
                  const Text(
                      '同一局域网内的同屏协助工具：双方明确同意后，一方可以查看另一方的屏幕并协助操作。画面以每秒数帧的节奏在局域网内加密传输，不经过任何服务器。'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('防滥用设计', style: TextStyle(fontSize: 16)),
                  SizedBox(height: 8),
                  Text('• 只有请求协助的一方能生成配对码，5 分钟过期且只能用一次，输错 5 次锁定。'),
                  SizedBox(height: 6),
                  Text('• 每次共享都要在系统弹窗里点同意，不能在后台偷偷开始。'),
                  SizedBox(height: 6),
                  Text('• 共享时有常驻通知，被协助的一方随时可以断开。'),
                  SizedBox(height: 6),
                  Text('• 输密码、支付等敏感画面会自动变黑。'),
                  SizedBox(height: 6),
                  Text('• 无账号、不录制、画面不经过任何服务器。'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Card(
            child: ListTile(
              leading: Icon(Icons.code),
              title: Text('开源许可'),
              subtitle: Text('GPLv3，免费开源。'),
            ),
          ),
        ],
      ),
    );
  }
}
