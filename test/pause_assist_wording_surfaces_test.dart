// v0.6.381 third-order cross-surface pass #168: the '暂停协助'
// wording — 4 occurrences, one meaning: the assisted side
// (the owner) pauses on purpose — paused, not ended, and only
// ever from the owner's side. Two sites were only counted in
// aggregate before and are newly pinned here line by line:
// the host paused face (session_pages:4331) and the
// controller-side face (session_pages:5003). The stop-menu
// title (4093) and button (4099) were already pinned by
// stop_menu, dialog_title and pause_wording tests
// (cross-checked, not re-pinned here except as census counts).
// Counts are occurrences; all four sit on separate lines.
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
  test('total: 4 暂停协助 across the library', () {
    expect(_count(_lib(), '暂停协助'), 4);
  });

  test('newly pinned: host face and controller face, line by line', () {
    final src = _lib();
    expect(_count(src, "child: Text('已暂停协助')"), 1);
    expect(_count(src, "return '对方已暂停协助'"), 1);
  });

  test('split: owner faces x2, controller face x1, button x1', () {
    final src = _lib();
    expect(_count(src, '已暂停协助'), 3);
    expect(_count(src, '对方已暂停协助'), 1);
    expect(_count(src, "child: const Text('暂停协助')"), 1);
    expect(
        _count(src, "title: Text(paused ? '已暂停协助' : '协助已冻结')"), 1);
  });
}
