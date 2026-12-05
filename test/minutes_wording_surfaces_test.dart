// v0.6.417 third-order cross-surface pass #204: the bare '分钟'
// wording — 5 occurrences in three groups: 5 分钟内有效 x3,
// 5 分钟过期 x1, '$m 分钟' x1. 分钟 means only how many
// minutes — the pairing code is valid for 5 minutes, history
// durations are minutes and seconds. No total census for bare
// '分钟' existed before. This pass pins only the total and the
// three-way split. Note: session 1657/1658 are the two branches
// of one ternary, both carrying '5 分钟内有效'; main 1538 is
// the same sentence #132 pins for the three anti-abuse rules.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n');

String _file(String name) => File('lib/$name').readAsStringSync();

int _count(String region, String needle) =>
    needle.allMatches(region).length;

void main() {
  test('total: 5 分钟 across the library', () {
    expect(_count(_lib(), '分钟'), 5);
  });

  test('split: 5 分钟内有效 x3, 5 分钟过期 x1, \$m 分钟 x1', () {
    final src = _lib();
    expect(_count(src, '5 分钟内有效'), 3);
    expect(_count(src, '5 分钟过期'), 1);
    expect(_count(src, r"'$m 分钟'"), 1);
  });

  test('the two ternary branches and the rules sentence', () {
    final src = _lib();
    expect(_count(src, '5 分钟内有效，地址 '), 1);
    expect(_count(src, '配对码 5 分钟过期、只能用一次、输错 5 次锁定。'), 1);
  });

  test('the file split', () {
    expect(_count(_file('main.dart'), '分钟'), 2);
    expect(_count(_file('session_pages.dart'), '分钟'), 2);
    expect(_count(_file('history.dart'), '分钟'), 1);
  });
}
