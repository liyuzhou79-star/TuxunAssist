// v0.6.196 toggle set pass: this app's user-flippable
// controls are few, and each one's FORM is its
// meaning. A switch is a persistent setting — the
// switches are SwitchListTiles (three on the settings
// page — the app lock joined in v0.6.207; a fourth, the
// invisible-apps auto-home, sits on the hidden-apps
// page since v0.6.206), each writing
// straight to AppSettings
// (SharedPreferences) so the choice survives a restart.
// A checkbox is a one-time "I have read and accept" —
// the only checkbox is the anti-fraud acknowledgment,
// held in page state only and never persisted
// (v0.6.102/v0.6.144), gating the 继续 button. The two
// forms never trade roles: making the acknowledgment a
// switch would dress a per-launch safety read as a
// saved preference. There is no raw Switch anywhere —
// every 'Switch(' hit in lib/ is the fadeSwitch motion
// helper (tabled in v0.6.185) — no radio group (the
// multi-value preferences — stream quality, and the
// invisible-apps mode since v0.6.206 — are
// SegmentedButtons that also persist), and no slider.
// The permissions page deliberately has no toggles: a
// permission is system-owned state the app can only
// detect and deep-link to, never switch. This ledger
// pins the census so a new flippable control in the
// wrong form fails here first.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n');

int _count(String needle) => needle.allMatches(_lib()).length;

void main() {
  test('switches are exactly the four persisted settings', () {
    expect(_count('SwitchListTile('), 4);
    expect(_count("title: const Text('会话时保持屏幕常亮')"), 1);
    expect(_count("title: const Text('启动时提醒连接 Shizuku')"), 1);
    expect(_count("title: const Text('名单应用打开时自动回到桌面')"), 1);
    expect(_count("title: const Text('应用锁')"), 1);
    expect(_count('AppSettings.setKeepScreenOn'), 1);
    expect(_count('AppSettings.setShizukuPromptOnLaunch'), 1);
    expect(_count('AppSettings.setHiddenAppsAutoHome'), 1);
    // The app-lock switch writes twice (on and off are
    // separate guarded flows, v0.6.207).
    expect(_count('AppSettings.setAppLockEnabled'), 2);
  });

  test('the only checkbox is the anti-fraud acknowledgment', () {
    expect(_count('CheckboxListTile('), 1);
    expect(_count('我已看懂上面的提醒'), 1);
  });

  test('no other flippable form exists', () {
    // Every 'Switch(' hit is the fadeSwitch motion helper.
    expect(_count('Switch(') - _count('fadeSwitch('), 0);
    expect(_count('Switch.adaptive'), 0);
    expect(_count('CupertinoSwitch'), 0);
    expect(_count('Checkbox('), 0);
    expect(_count('Radio('), 0);
    expect(_count('RadioListTile('), 0);
    expect(_count('Slider('), 0);
  });

  test('the multi-value preferences are segmented buttons', () {
    expect(_count('SegmentedButton<int>('), 1);
    expect(_count('AppSettings.setStreamWidth'), 1);
    // The invisible-apps mode (v0.6.206): the second
    // multi-value preference takes the same form.
    expect(_count('SegmentedButton<String>('), 1);
    expect(_count('AppSettings.setHiddenAppsMode'), 1);
  });
}
