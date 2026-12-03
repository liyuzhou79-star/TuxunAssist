import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_settings.dart';
import 'motion.dart';
import 'native_bridge.dart';

/// The invisible-apps list (v0.6.206): which apps must not
/// appear in the shared screen while this phone is being
/// assisted. Owner-only by construction — the surface
/// lives in this phone's settings, and no wire message
/// carries the list, the mode, or an edit. The host's
/// session page re-reads these settings every poll tick,
/// so a saved edit applies within about two seconds
/// whenever it was made.
///
/// v0.6.313: every row shows the app's system icon
/// (40x40, rounded 12dp) with a faint divider between
/// rows, per the user's screenshot; icons are fetched
/// once per page open in a single batch call and cached
/// in state, a neutral placeholder standing in for any
/// icon the system will not hand over.
class HiddenAppsPage extends StatefulWidget {
  const HiddenAppsPage({super.key});

  @override
  State<HiddenAppsPage> createState() => _HiddenAppsPageState();
}

class _HiddenAppsPageState extends State<HiddenAppsPage> {
  bool _loading = true;
  String _mode = 'black';
  bool _autoHome = false;
  List<Map<String, String>> _apps = const <Map<String, String>>[];
  Set<String> _listed = <String>{};
  Map<String, Uint8List> _icons = const <String, Uint8List>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final mode = await AppSettings.hiddenAppsMode();
    final autoHome = await AppSettings.hiddenAppsAutoHome();
    final listed = await AppSettings.hiddenAppsPackages();
    final apps = await NativeBridge.installedApps();
    if (!mounted) return;
    setState(() {
      _mode = mode;
      _autoHome = autoHome;
      _listed = listed.toSet();
      _apps = apps;
      _loading = false;
    });
    _loadIcons();
  }

  /// Icons arrive after the list: one batch call for the
  /// whole page, cached in state so rebuilds (scrolling,
  /// mode switches, toggles) never re-fetch. A page that
  /// is left drops the cache with its state.
  Future<void> _loadIcons() async {
    final icons = await NativeBridge.appIcons(
        _apps.map((app) => app['package']!).toList());
    if (!mounted) return;
    setState(() => _icons = icons);
  }

  Future<void> _toggle(String package) async {
    setState(() {
      if (!_listed.remove(package)) _listed.add(package);
    });
    await AppSettings.setHiddenAppsPackages(_listed.toList());
  }

  /// One row's icon slot: the system icon once it has
  /// arrived (fadeSwitch 200 ms), a neutral tonal square
  /// with a generic app glyph until then — never empty,
  /// never a crash, whatever the system hands back.
  Widget _iconSlot(String package) {
    final bytes = _icons[package];
    return fadeSwitch(
      context: context,
      ms: 200,
      child: bytes == null
          ? Container(
              key: const ValueKey('placeholder'),
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.apps,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            )
          : ClipRRect(
              key: const ValueKey('icon'),
              borderRadius: BorderRadius.circular(12),
              child: Image.memory(
                bytes,
                width: 40,
                height: 40,
                fit: BoxFit.cover,
              ),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('协助时不可见的应用')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Entrance(
            delayMs: 0,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment<String>(
                            value: 'black', label: Text('黑名单')),
                        ButtonSegment<String>(
                            value: 'white', label: Text('白名单')),
                      ],
                      selected: <String>{_mode},
                      onSelectionChanged: (selection) async {
                        HapticFeedback.selectionClick();
                        final mode = selection.first;
                        setState(() => _mode = mode);
                        await AppSettings.setHiddenAppsMode(mode);
                      },
                    ),
                    const SizedBox(height: 8),
                    Text(_mode == 'white' ? '只有名单里的应用可见。' : '名单里的应用不可见。'),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Entrance(
            delayMs: 60,
            child: Card(
              child: SwitchListTile(
                title: const Text('名单应用打开时自动回到桌面'),
                subtitle: const Text('打开名单应用时，本机自动按一次主页键。'),
                value: _autoHome,
                onChanged: (value) async {
                  HapticFeedback.selectionClick();
                  setState(() => _autoHome = value);
                  await AppSettings.setHiddenAppsAutoHome(value);
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          Entrance(
            delayMs: 120,
            child: Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                    child: Text(
                      '全部应用 · 已选 ${_listed.length} 个',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Row(
                        children: [
                          CircularProgressIndicator(),
                          SizedBox(width: 12),
                          Text('正在读取应用列表…'),
                        ],
                      ),
                    )
                  else if (_apps.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('没读到可启动的应用。'),
                    )
                  else
                    for (var i = 0; i < _apps.length; i++) ...[
                      ListTile(
                        leading: _iconSlot(_apps[i]['package']!),
                        title: Text(_apps[i]['label']!),
                        subtitle: Text(_apps[i]['package']!),
                        trailing: fadeSwitch(
                          context: context,
                          ms: 200,
                          child: _listed.contains(_apps[i]['package'])
                              ? const Icon(Icons.visibility_off,
                                  key: ValueKey('listed'))
                              : const SizedBox(
                                  key: ValueKey('unlisted')),
                        ),
                        onTap: () => _toggle(_apps[i]['package']!),
                      ),
                      if (i < _apps.length - 1)
                        const Divider(height: 1, indent: 72, endIndent: 16),
                    ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Entrance(
            delayMs: 180,
            child: Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('支付、银行类应用一直不可见，不用加。'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
