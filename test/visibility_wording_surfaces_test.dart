// v0.6.398 third-order cross-surface pass #185: the bare '可见'
// wording — 7 occurrences in two groups: 不可见 x6, 可见 x1.
// The 7 were only ever piecemeal-pinned by earlier passes (12
// files); no total census existed before. This pass pins only
// the total and the two-way split. Note: line 145 carries both
// occurrences (bare 可见 in the white-list branch, 不可见 in
// the black-list branch) — count occurrences, not lines.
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
  test('total: 7 可见 across the library', () {
    expect(_count(_lib(), '可见'), 7);
  });

  test('split: 不可见 x6, 可见 x1', () {
    final src = _lib();
    expect(_count(src, '不可见'), 6);
    expect(_count(src, '只有名单里的应用可见'), 1);
  });

  test('the six 不可见 lines, one by one', () {
    final src = _lib();
    expect(_count(src, '协助时不可见的应用'), 2);
    expect(_count(src, '名单里的应用不可见'), 1);
    expect(_count(src, '一直不可见'), 1);
    expect(_count(src, '对方打开了不可见的应用'), 1);
    expect(_count(src, '已被对方设为不可见'), 1);
  });

  test('line 145 carries both: white-list branch visible, black-list branch hidden', () {
    final src = _lib();
    expect(
      _count(
        src,
        "Text(_mode == 'white' ? '只有名单里的应用可见。' : '名单里的应用不可见。'),",
      ),
      1,
    );
  });
}
