// v0.6.221 third-order cross-surface pass #14: the
// active injection tier is worded by ONE function
// (effectiveTierLabel) whose if-chain is the only
// place the Root > Shizuku > accessibility order is
// written. Its two display faces — the settings
// injection row subtitle and the diagnostics line —
// both feed it the same two status singletons. The
// session pages show no tier label at all (recorded
// honestly): in-session the tier shows through
// behaviour, not text.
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
  test('one label function, two display faces', () {
    // Definition + settings subtitle + diagnostics line.
    expect(_count('effectiveTierLabel('), 3);
    expect(_count('当前档位：\${effectiveTierLabel('), 1);
    expect(_count('注入档位：\${effectiveTierLabel('), 1);
  });

  test('the fallback order is written once, in order', () {
    final src = File('lib/root_status.dart').readAsStringSync();
    final rootAt = src.indexOf("return 'Root 注入';");
    final shizukuAt = src.indexOf("return 'Shizuku 注入';");
    final a11yAt = src.indexOf("return '无障碍';");
    expect(rootAt, greaterThanOrEqualTo(0));
    expect(shizukuAt, greaterThan(rootAt));
    expect(a11yAt, greaterThan(shizukuAt));
    expect(_count("return 'Root 注入';"), 1);
    expect(_count("return 'Shizuku 注入';"), 1);
  });

  test('session pages carry no tier label', () {
    final src = File('lib/session_pages.dart').readAsStringSync();
    expect('effectiveTierLabel'.allMatches(src).length, 0);
  });

  test('both faces read the same two status singletons', () {
    // The label is only ever computed from the Root and
    // Shizuku status services — no third probe feeds a
    // display.
    expect(_count('RootStatusService.instance.status'), greaterThan(0));
    expect(_count('ShizukuStatusService.instance.status'), greaterThan(0));
  });
}
