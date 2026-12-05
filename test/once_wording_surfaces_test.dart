// v0.6.407 third-order cross-surface pass #194: the bare '一次'
// wording — 10 occurrences in six groups: 再试一次 x4, 只能用一次
// x2, 上一次协助 x1, 按一次主页键 x1, 试一次 x1, 再输一次 x1.
// The 10 were only ever piecemeal-pinned by earlier passes; no
// total census existed before. This pass pins only the total and
// the six-way split. Note: bare '试一次' would also match inside
// '再试一次' (x4) — the demo sentence is pinned by its full text
// instead.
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
  test('total: 10 一次 across the library', () {
    expect(_count(_lib(), '一次'), 10);
  });

  test('split: try again x4, one-use x2, last time x1, one press x1, try once x1, retype x1', () {
    final src = _lib();
    expect(_count(src, '再试一次'), 4);
    expect(_count(src, '只能用一次'), 2);
    expect(_count(src, '上一次协助'), 1);
    expect(_count(src, '按一次主页键'), 1);
    expect(_count(src, '输入上面的码试一次'), 1);
    expect(_count(src, '再输一次'), 1);
  });

  test('the four try-again sentences, each x1', () {
    final src = _lib();
    expect(_count(src, '请让对方在请求卡上点“同意”，然后再试一次。'), 1);
    expect(_count(src, '让对方回到那页、看一眼有没有报监听没启动，再试一次。'), 1);
    expect(_count(src, 'PIN 不对，再试一次。'), 1);
    expect(_count(src, '没开成功，再试一次。'), 1);
  });

  test('the five other one-time sentences, each x1', () {
    final src = _lib();
    expect(_count(src, '上一次协助已结束。需要再次协助时，把新配对码给对方。'), 1);
    expect(_count(src, '本机演示：输入上面的码试一次。'), 1);
    expect(_count(src, '还剩 \$left 秒，只能用一次。'), 1);
    expect(_count(src, '打开名单应用时，本机自动按一次主页键。'), 1);
    expect(_count(src, "labelText: '再输一次'"), 1);
  });
}
