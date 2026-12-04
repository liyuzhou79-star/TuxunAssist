// v0.6.348 third-order cross-surface pass #136: the '悬浮'
// wording — 4 occurrences. Floating means only one thing:
// the floating stop bar that hovers on screen during a
// session. The three '悬浮窗' lines each do their own job:
// the diagnostics line states the permission (on/off), the
// home entry is the action (one tap to enable), the settings
// row is the switch itself (title + a subtitle spelling out
// what enabling adds). The full name '悬浮停止条' appears
// exactly once — in that subtitle, the only place naming
// what enabling actually adds.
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
  test('total: 4 悬浮 across the library', () {
    expect(_count(_lib(), '悬浮'), 4);
  });

  test('悬浮窗 x3: status, action, switch', () {
    final src = _lib();
    expect(_count(src, '悬浮窗'), 3);
    expect(_count(src, '悬浮窗：'), 1);
    expect(_count(src, '一键开悬浮窗'), 1);
  });

  test('settings row: title once, subtitle names the bar', () {
    final src = _lib();
    expect(_count(src, "title: '悬浮窗'"), 1);
    expect(_count(src, '不开也能用，开了多一个悬浮停止条。'), 1);
    expect(_count(src, '悬浮停止条'), 1);
  });
}
