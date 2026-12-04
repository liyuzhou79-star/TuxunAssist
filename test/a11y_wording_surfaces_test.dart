// v0.6.396 third-order cross-surface pass #183: the bare '无障碍'
// wording — 11 occurrences in eight groups: injection-tier
// sentences x4, title x1, open-settings button x1, tier label
// x1, go-enable button x1, peer-not-enabled x1, peer-not-yet
// x1, diagnostics x1. The 11 were only ever piecemeal-pinned
// by earlier passes; no total census existed before. This pass
// pins only the total and the eight-way split.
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
  test('total: 11 无障碍 across the library', () {
    expect(_count(_lib(), '无障碍'), 11);
  });

  test('split: tier x4, title x1, button x1, label x1, go-enable x1, peer x2, diagnostics x1', () {
    final src = _lib();
    expect(_count(src, '无障碍已开启'), 1);
    expect(_count(src, '无障碍未开启'), 3);
    expect(_count(src, "Text('无障碍',"), 1);
    expect(_count(src, '打开无障碍设置'), 1);
    expect(_count(src, "return '无障碍';"), 1);
    expect(_count(src, '去开启无障碍'), 1);
    expect(_count(src, '对方未开启无障碍'), 1);
    expect(_count(src, '对方还没开无障碍'), 1);
    expect(
      _count(src, r"'无障碍：${a11y ? '已开启' : '未开启'}',"),
      1,
    );
  });

  test('the four injection-tier sentences, line by line', () {
    final src = _lib();
    for (final s in [
      '无障碍已开启，对方可操作。',
      '无障碍未开启，但对方可经 Root 操作。',
      '无障碍未开启，但对方可经 Shizuku 操作。',
      '无障碍未开启，对方只能看。',
    ]) {
      expect(_count(src, s), 1, reason: s);
    }
  });
}
