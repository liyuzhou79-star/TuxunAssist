// v0.6.196 toggle set pass: this app has exactly three
// user-flippable controls, and each one's FORM is its
// meaning. A switch is a persistent setting — the only
// two switches are the settings page's SwitchListTiles,
// each writing straight to AppSettings
// (SharedPreferences) so the choice survives a restart.
// A checkbox is a one-time "I have read and accept" —
// the only checkbox is the anti-fraud acknowledgment,
// held in page state only and never persisted
// (v0.6.102/v0.6.144), gating the 继续 button. The two
// forms never trade roles: making the acknowledgment a
// switch would dress a per-launch safety read as a
// saved preference. There is no raw Switch anywhere —
// every 'Switch(' hit in lib/ is the fadeSwitch motion
// helper (tabled in v0.6.185) — no radio group (the one
// multi-value preference, stream quality, is a
// SegmentedButton that also persists), and no slider.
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
  test('switches are exactly the two persisted settings', () {
    expect(_count('SwitchListTile('), 2);
    expect(_count("title: const Text('会话时保持屏幕常亮')"), 1);
    expect(_count("title: const Text('启动时提醒连接 Shizuku')"), 1);
    expect(_count('AppSettings.setKeepScreenOn'), 1);
    expect(_count('AppSettings.setShizukuPromptOnLaunch'), 1);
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

  test('the one multi-value preference is a segmented button', () {
    expect(_count('SegmentedButton<int>('), 1);
    expect(_count('AppSettings.setStreamWidth'), 1);
  });
}
