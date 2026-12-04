// v0.6.385 third-order cross-surface pass #172: the '自己'
// wording — 1 occurrence, one meaning: the same phone cannot
// find itself — a system limit, two phones are needed to find
// each other. It sits on the join page's empty-discovery hint
// (session_pages:2961) and was never pinned by any test before;
// this pass pins the whole line. Its neighbours on the same
// line (搜不到 / 限制 / 一般) are also ×1 each and 0-pinned,
// so they are pinned here as the split.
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
  test('total: 1 自己 across the library', () {
    expect(_count(_lib(), '自己'), 1);
  });

  test('newly pinned: the whole hint line, line by line', () {
    final src = _lib();
    expect(
        _count(
            src,
            "Text('同一台手机一般搜不到自己，是系统限制；两台手机才能互搜。',"),
        1);
  });

  test('split: the line in four pieces, each x1', () {
    final src = _lib();
    expect(_count(src, '搜不到自己'), 1);
    expect(_count(src, '是系统限制'), 1);
    expect(_count(src, '两台手机才能互搜'), 1);
    expect(_count(src, '一般'), 1);
  });
}
