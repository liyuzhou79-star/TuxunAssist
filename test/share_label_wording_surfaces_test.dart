// v0.6.412 third-order cross-surface pass #199: the bare '分享'
// wording — 7 occurrences in four groups: 分享按钮 x3,
// 分享记录 x2, 分享文件 x1, 注释 x1. The seven were only ever
// piecemeal-pinned by earlier passes (share_entries /
// history_share / code_share / share_wording for 共享); no
// total census for bare '分享' existed before. This pass pins
// only the total and the four-way split. Note: the three
// buttons are byte-identical lines ('label: const Text('分享')')
// in two files — pin the file split (main x1, session_pages x2)
// instead of pretending the lines differ.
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
  test('total: 7 分享 across the library', () {
    expect(_count(_lib(), '分享'), 7);
  });

  test('split: button x3, record x2, file x1, comment x1', () {
    final src = _lib();
    expect(_count(src, "label: const Text('分享')"), 3);
    expect(_count(src, '分享记录'), 2);
    expect(_count(src, '分享文件'), 1);
    expect(_count(src, '复制/分享/大字/朗读'), 1);
  });

  test('the three share tooltips', () {
    final src = _lib();
    expect(_count(src, "tooltip: '分享记录'"), 2);
    expect(_count(src, "tooltip: '分享文件'"), 1);
  });

  test('the comment line and the button split by file', () {
    final src = _lib();
    expect(_count(src, '// tappable, matching 复制/分享/大字/朗读.'), 1);
    expect(_count(_file('main.dart'), '分享'), 1);
    expect(_count(_file('session_pages.dart'), '分享'), 6);
  });
}
