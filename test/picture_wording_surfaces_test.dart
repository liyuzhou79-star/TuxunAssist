// v0.6.394 third-order cross-surface pass #181: the bare '画面'
// wording — 14 occurrences in ten groups: sensitive blackout
// x2, no-server x2, paused x2, peer fps x1, stale-frame x1,
// can-see x1, placeholder x1, semantic label x1, quality x2,
// hidden-list x1. The 14 were only ever piecemeal-pinned by
// earlier passes (20 files); no total census existed before.
// This pass pins only the total and the ten-way split.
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
  test('total: 14 画面 across the library', () {
    expect(_count(_lib(), '画面'), 14);
  });

  test('split: blackout x2, no-server x2, paused x2, fps x1, stale x1, can-see x1, placeholder x1, label x1, quality x2, hidden-list x1', () {
    final src = _lib();
    expect(_count(src, '会自动变黑'), 2);
    expect(_count(src, '不经过'), 2);
    expect(_count(src, '画面已暂停'), 2);
    expect(_count(src, '对方画面'), 1);
    expect(_count(src, '画面几秒没更新'), 1);
    expect(_count(src, '能看画面'), 1);
    expect(_count(src, '画面会出现在这里'), 1);
    expect(_count(src, '对方的屏幕画面'), 1);
    expect(_count(src, '画面清晰度'), 2);
    expect(_count(src, '共享画面里'), 1);
  });

  test('the two no-server lines say it in two faces', () {
    final src = _lib();
    expect(_count(src, '画面加密直传，不经过服务器。'), 1);
    expect(_count(src, '画面不经过任何服务器。'), 1);
  });
}
