// v0.6.405 third-order cross-surface pass #192: the bare '生成'
// wording — 13 occurrences in four groups: 请重新生成 x7,
// 请对方重新生成 x3, the regenerate button label x2, one comment
// x1. The two 请 phrases were already pinned by imperative_please
// (#175); the button labels and the comment were never pinned, and
// no total census existed before. This pass pins only the total
// and the four-way split. Note: '请对方重新生成' does not contain
// '请重新生成' — the two needles are disjoint.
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
  test('total: 13 生成 across the library', () {
    expect(_count(_lib(), '生成'), 13);
  });

  test('split: regenerate x7, ask-peer x3, button x2, comment x1', () {
    final src = _lib();
    expect(_count(src, '请重新生成'), 7);
    expect(_count(src, '请对方重新生成'), 3);
    expect(_count(src, "label: const Text('重新生成')"), 2);
    expect(_count(src, 'and the 重新生成'), 1);
  });

  test('repeated sentence: expired code x5', () {
    final src = _lib();
    expect(_count(src, '配对码已失效，请重新生成。'), 5);
  });

  test('the five other regenerate sentences, each x1', () {
    final src = _lib();
    expect(_count(src, '对方配对码已锁定，请对方重新生成。'), 1);
    expect(_count(src, '配对码已过期，请对方重新生成。'), 1);
    expect(_count(src, '这个配对码已经用过了，请对方重新生成。'), 1);
    expect(_count(src, '错误次数太多，这个配对码已锁定，请重新生成。'), 1);
    expect(_count(src, '这个码已用过，请重新生成。'), 1);
  });
}
