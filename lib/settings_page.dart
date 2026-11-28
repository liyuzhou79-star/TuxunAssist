import 'package:flutter/material.dart';

import 'app_settings.dart';
import 'native_bridge.dart';

/// Settings page. Only settings that change real behaviour live here.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final TextEditingController _nameInput = TextEditingController();
  String _systemName = '';
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final custom = await AppSettings.deviceName();
    final system = await NativeBridge.deviceName();
    if (!mounted) return;
    setState(() {
      _nameInput.text = custom;
      _systemName = system;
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
        ],
      ),
    );
  }
}
