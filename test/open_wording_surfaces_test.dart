// v0.6.374 third-order cross-surface pass #161: the '打开'
// wording — 17 occurrences, one meaning: opening something
// (an app, a page, a setting, the camera, Shizuku). Four
// were unpinned and are newly pinned by this pass: the
// Shizuku comment (native_bridge:665), the Shizuku open
// failure (main:1033), the '打开 Shizuku' button (main:1348),
// and the '打开无障碍设置' button (main:1219). Everything
// else was already pinned by shizuku_request_hint,
// app_lock/fingerprint/locked, hidden_apps_page/record_line,
// hidden_alert/notification, dialog_title/peer_wording,
// ongoing/scanner, report_page/scan_report, or
// bank_wording/fraud_warning tests (cross-checked, not
// re-pinned here except as census counts). Counts are
// occurrences, not lines: session_pages:4028 holds 2, and
// settings_page:525 is a ternary with one per branch.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n');

int _count(String region, String needle) =>
    needle.allMatches(region).length;

void main() {
  test('total: 17 打开 across the library', () {
    expect(_count(_lib(), '打开'), 17);
  });

  test('Shizuku: one action, four faces', () {
    final src = _lib();
    expect(_count(src, '打开 Shizuku'), 4);
    expect(_count(src, '没能打开 Shizuku'), 1);
    expect(_count(src, "child: const Text('打开 Shizuku')"), 1);
    expect(_count(src, 'shows the 打开 Shizuku'), 1);
  });

  test('app lock and hidden apps: active and passive kept apart', () {
    final src = _lib();
    expect(_count(src, '打开应用要先用'), 2);
    expect(_count(src, '名单应用打开'), 2);
    expect(_count(src, '对方打开了'), 2);
    expect(_count(src, '名单应用被打开'), 1);
    expect(_count(src, '打开名单应用时'), 1);
  });

  test('singletons: scanner, camera, link, ban, accessibility', () {
    final src = _lib();
    expect(_count(src, '让对方打开'), 1);
    expect(_count(src, '正在打开相机'), 1);
    expect(_count(src, '在 TuxunAssist 中打开'), 1);
    expect(_count(src, '不要打开银行'), 1);
    expect(_count(src, "const Text('打开无障碍设置')"), 1);
  });
}
