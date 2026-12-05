// v0.6.408 third-order cross-surface pass #195: the bare '系统'
// wording — 9 occurrences in seven groups: 系统会弹窗确认 x2,
// 系统弹窗同意 x1, 系统停止 x2, 系统名 x1, 系统限制 x1,
// 系统暂停 x1, 系统级注入 x1. The three 弹窗 sentences were
// already pinned by #187 (that was the bare '弹窗' total, not the
// bare '系统' total); the other six were never total-censused.
// This pass pins only the total and the seven-way split. Note:
// bare '系统弹窗' is only x1 (1540) — 1171/4374 are '系统会弹窗',
// so the 弹窗 sentences are pinned by their full text instead.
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
  test('total: 9 系统 across the library', () {
    expect(_count(_lib(), '系统'), 9);
  });

  test('split: will-popup x2, popup-agree x1, stopped x2, name x1, limit x1, paused x1, level-inject x1', () {
    final src = _lib();
    expect(_count(src, '系统会弹窗'), 2);
    expect(_count(src, '系统弹窗同意'), 1);
    expect(_count(src, '系统停止'), 2);
    expect(_count(src, '系统名'), 1);
    expect(_count(src, '系统限制'), 1);
    expect(_count(src, '系统暂停'), 1);
    expect(_count(src, '系统级注入'), 1);
  });

  test('the three popup sentences, each x1', () {
    final src = _lib();
    expect(_count(src, '未开始，开始时系统会弹窗确认。'), 1);
    expect(_count(src, '点按钮开始共享，系统会弹窗确认。'), 1);
    expect(_count(src, '每次共享都要系统弹窗同意，不能后台偷开。'), 1);
  });

  test('the six other system sentences, each x1', () {
    final src = _lib();
    expect(_count(src, "return '系统停止';"), 1);
    expect(_count(src, '共享已被系统停止，点按钮重新开始。'), 1);
    expect(_count(src, '留空则用系统名（'), 1);
    expect(_count(src, '同一台手机一般搜不到自己，是系统限制；两台手机才能互搜。'), 1);
    expect(_count(src, '对方的屏幕共享被系统暂停，等对方重新开始。'), 1);
    expect(_count(src, '不开也能用，授权后走系统级注入。'), 1);
  });
}
