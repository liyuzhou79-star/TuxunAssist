// v0.6.384 third-order cross-surface pass #171: the '本机'
// wording — 9 occurrences, one meaning: this phone itself
// (as opposed to the peer phone). No total census existed
// before; the other 8 occurrences were already pinned
// piecemeal by device_name / diagnostics / broadcast /
// pairing_demo / join_page / hidden_apps / input tests, and
// only the lan_session:414 comment was never pinned at all.
// This pass pins the total and that comment line by line.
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
  test('total: 9 本机 across the library', () {
    expect(_count(_lib(), '本机'), 9);
  });

  test('newly pinned: the lan_session comment, line by line', () {
    final src = _lib();
    expect(
        _count(src, 'Whether the join page shows its 本机自检 card'), 1);
  });

  test('split: 自检 x2, 名称 x2, 配对演示 x2, rest x1 each', () {
    final src = _lib();
    expect(_count(src, '本机自检'), 2);
    expect(_count(src, '广播中 · 本机 IP'), 1);
    expect(_count(src, '本机名称'), 2);
    expect(_count(src, '本机配对演示'), 2);
    expect(_count(src, '本机演示：输入上面的码试一次。'), 1);
    expect(_count(src, '本机自动按一次主页键'), 1);
  });
}
