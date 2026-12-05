// v0.6.410 third-order cross-surface pass #197: the bare '操作'
// wording — 8 occurrences in four groups: 对方可操作族 x3,
// 帮…操作 x3, 只能看不能操作 x1, 能看您的屏幕并操作 x1.
// The eight were only ever piecemeal-pinned by earlier passes
// (a11y/enabled/consent/lan/peer); no total census existed
// before. This pass pins only the total and the four-way
// split. Note: bare '帮操作' is only x1 (1524) — 321 is
// '帮对方操作' and 334 is '帮你操作', neither contains it;
// pin the help group by full phrases instead.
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
  test('total: 8 操作 across the library', () {
    expect(_count(_lib(), '操作'), 8);
  });

  test('split: peer-can-operate x3, help-operate x3, view-only x1, view-and-operate x1', () {
    final src = _lib();
    expect(_count(src, '对方可操作'), 1);
    expect(_count(src, '对方可经 Root 操作'), 1);
    expect(_count(src, '对方可经 Shizuku 操作'), 1);
    expect(_count(src, '帮对方操作'), 1);
    expect(_count(src, '帮你操作'), 1);
    expect(_count(src, '帮操作'), 1);
    expect(_count(src, '只能看不能操作'), 1);
    expect(_count(src, '能看您的屏幕并操作'), 1);
  });

  test('the three peer-can-operate sentences, each x1', () {
    final src = _lib();
    expect(_count(src, '无障碍已开启，对方可操作。'), 1);
    expect(_count(src, '无障碍未开启，但对方可经 Root 操作。'), 1);
    expect(_count(src, '无障碍未开启，但对方可经 Shizuku 操作。'), 1);
  });

  test('the five other operate sentences, each x1', () {
    final src = _lib();
    expect(_count(src, '看对方屏幕，帮对方操作。'), 1);
    expect(_count(src, '让对方看你的屏幕，帮你操作。'), 1);
    expect(_count(src, '局域网同屏协助：双方同意后才能看屏幕、帮操作。画面加密直传，不经过服务器。'), 1);
    expect(_count(src, '未开启，对方只能看不能操作。'), 1);
    expect(_count(src, '同意后能看您的屏幕并操作。'), 1);
  });
}
