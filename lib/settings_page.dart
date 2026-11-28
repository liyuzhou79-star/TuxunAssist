import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_settings.dart';
import 'main.dart';
import 'native_bridge.dart';

/// Settings page. Only settings that change real behaviour live here.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  String _shizuku = 'unavailable';

  final TextEditingController _nameInput = TextEditingController();
  String _systemName = '';
  bool _loaded = false;
  int _streamWidth = 540;
  bool _keepOn = false;

  @override
  void initState() {
    super.initState();
    _load();
    NativeBridge.shizukuStatus().then((s) {
      if (mounted) setState(() => _shizuku = s);
    });
  }

  Future<void> _load() async {
    final custom = await AppSettings.deviceName();
    final system = await NativeBridge.deviceName();
    final width = await AppSettings.streamWidth();
    final keepOn = await AppSettings.keepScreenOn();
    if (!mounted) return;
    setState(() {
      _nameInput.text = custom;
      _systemName = system;
      _streamWidth = width;
      _keepOn = keepOn;
      _loaded = true;
    });
  }

  @override
  void dispose() {
    _nameInput.dispose();
    super.dispose();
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
                    decoration: InputDecoration(
                      labelText: '名称',
                      hintText: _loaded ? '留空则用系统名（$_systemName）' : '',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton(
                      onPressed: () async {
                        await AppSettings.setDeviceName(_nameInput.text);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('已保存')),
                        );
                      },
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
                  const Text('画面越清晰，流量越大。下次共享时生效。'),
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
                  title: const Text('Shizuku 增强'),
                  subtitle: Text(shizukuStatusLabel(_shizuku)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const PermissionsPage()),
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
