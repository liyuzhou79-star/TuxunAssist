// v0.6.420 third-order cross-surface pass #207: the bare '一致'
// wording — 4 occurrences in two groups: 不一致 x2, 与对方一致才对
// x2. 一致 means only whether the two sides match — the file
// doesn't match, the fingerprints must match, the two inputs
// don't match. No total census for bare '一致' existed before.
// This pass pins only the total and the two-way split. Note:
// 4322/5101 are byte-identical lines — pin by line, not pretend
// they differ.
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
  test('total: 4 一致 across the library', () {
    expect(_count(_lib(), '一致'), 4);
  });

  test('split: 不一致 x2, 与对方一致才对 x2', () {
    final src = _lib();
    expect(_count(src, '不一致'), 2);
    expect(_count(src, '与对方一致才对'), 2);
  });

  test('the two 不一致 sentences', () {
    final src = _lib();
    expect(_count(src, '收到的文件和对方确认的不一致，已拒绝。'), 1);
    expect(_count(src, '两次输入不一致。'), 1);
  });

  test('the file split', () {
    expect(_count(_file('session_pages.dart'), '一致'), 3);
    expect(_count(_file('settings_page.dart'), '一致'), 1);
  });
}
