// v0.6.415 third-order cross-surface pass #202: the bare '还剩'
// wording — 5 occurrences in four groups: '还剩 $_left 秒' x2,
// '还剩 $left 秒，只能用一次。' x1, doc comment x1, '（还剩
// $secondsLeft 秒）' x1. 还剩 means only how many seconds are
// left on a countdown — the pairing code, or the reconnect.
// No total census for bare '还剩' existed before. This pass pins
// only the total and the four-way split. Note: countdown 150 and
// session 816 are byte-identical copies of one ternary — pin the
// file split (countdown x2 of the pair, session x1), not pretend
// the lines differ; lan 153 also carries '中断' (#200's word).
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
  test('total: 5 还剩 across the library', () {
    expect(_count(_lib(), '还剩'), 5);
  });

  test('split: code countdown x2, one-use line x1, comment x1, reconnect x1',
      () {
    final src = _lib();
    expect(_count(src, r"'还剩 $_left 秒'"), 2);
    expect(_count(src, r"'还剩 $left 秒，只能用一次。'"), 1);
    expect(_count(src, r"'还剩 N 秒' line"), 1);
    expect(_count(src, r"（还剩 $secondsLeft 秒）"), 1);
  });

  test('the two identical code-countdown copies split by file', () {
    expect(_count(_file('countdown_ring.dart'), r"'还剩 $_left 秒'"), 1);
    expect(_count(_file('session_pages.dart'), r"'还剩 $_left 秒'"), 1);
  });

  test('the file split', () {
    expect(_count(_file('countdown_ring.dart'), '还剩'), 3);
    expect(_count(_file('session_pages.dart'), '还剩'), 1);
    expect(_count(_file('lan_session.dart'), '还剩'), 1);
  });
}
