// v0.6.419 third-order cross-surface pass #206: the bare '清晰'
// wording — 5 occurrences in four groups: 清晰（720） x1,
// 画面清晰度 x2, 越清晰流量越大 x1, 档位标签 x1. 清晰 means only
// how sharp the picture is — the tier name, the quality row,
// the traffic reminder. No total census for bare '清晰' existed
// before. This pass pins only the total and the four-way split.
// Note: clear_wording is '清除', not '清晰' — different word,
// different file.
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
  test('total: 5 清晰 across the library', () {
    expect(_count(_lib(), '清晰'), 5);
  });

  test('split: tier name x1, quality row x2, traffic line x1, label x1',
      () {
    final src = _lib();
    expect(_count(src, '清晰（720）'), 1);
    expect(_count(src, '画面清晰度'), 2);
    expect(_count(src, '越清晰流量越大，下次共享生效。'), 1);
    expect(_count(src, "label: Text('清晰')"), 1);
  });

  test('the two 画面清晰度 lines', () {
    final src = _lib();
    expect(_count(src, '画面清晰度：'), 1);
    expect(_count(src, "Text('画面清晰度'"), 1);
  });

  test('the file split', () {
    expect(_count(_file('app_settings.dart'), '清晰'), 1);
    expect(_count(_file('settings_page.dart'), '清晰'), 4);
  });
}
