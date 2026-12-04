// v0.6.350 third-order cross-surface pass #138: the '开启'
// wording — 36 occurrences. Enable means only one thing:
// a switch or permission being in the on state. State and
// action stay apart: 22 occurrences are the 已开启/未开启
// state-word pairs (11 ternary lines), 4 are the a11y
// status sentences, 2 are the broadcast switch lines —
// all state. Only 4 are actions ('去开启' / '重新开启'):
// the re-listen button is quoted once more by the v0.6.353
// dead-listener warning under the host code.
// '已开启' and '未开启' always come in pairs: every one of
// the 11 ternary lines carries both, once each.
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
  test('total: 36 开启 across the library', () {
    expect(_count(_lib(), '开启'), 36);
  });

  test('state words: 已开启 x12, 未开启 x16, always paired', () {
    final src = _lib();
    expect(_count(src, '已开启'), 12);
    expect(_count(src, '未开启'), 16);
    expect(_count(src, "'已开启' : '未开启'"), 10);
    expect(_count(src, "'已开启'"), 10);
  });

  test('a11y status sentences: four situations, one function', () {
    final src = _lib();
    expect(_count(src, '无障碍已开启，对方可操作。'), 1);
    expect(_count(src, '无障碍未开启，但对方可经 Root 操作。'), 1);
    expect(_count(src, '无障碍未开启，但对方可经 Shizuku 操作。'), 1);
    expect(_count(src, '无障碍未开启，对方只能看。'), 1);
  });

  test('broadcast, actions, and the rest: state vs action', () {
    final src = _lib();
    expect(_count(src, '正在开启广播…'), 1);
    expect(_count(src, '广播未开启'), 1);
    // Button label + the v0.6.353 dead-listener warning quoting it.
    expect(_count(src, '重新开启监听'), 2);
    expect(_count(src, '去开启无障碍'), 1);
    expect(_count(src, '去「权限检查」里开启后回来扫。'), 1);
    expect(_count(src, '开启中'), 1);
    expect(_count(src, '对方未开启无障碍或 Shizuku，快捷键没生效。'), 1);
    expect(_count(src, '已用 Root 开启。'), 1);
  });
}
