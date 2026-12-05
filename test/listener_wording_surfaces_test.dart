// v0.6.397 third-order cross-surface pass #184: the bare '监听'
// wording — 8 occurrences in four groups: not listening x1,
// listener down x2, listener failed to start x3, restart
// listener x2. The 8 were only ever piecemeal-pinned by
// earlier passes; no total census existed before. This pass
// pins only the total and the four-way split. Note: line 257
// carries three 监听 in one sentence, and line 1793 carries two.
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
  test('total: 8 监听 across the library', () {
    expect(_count(_lib(), '监听'), 8);
  });

  test('split: not-listening x1, down x2, failed-to-start x3, restart x2', () {
    final src = _lib();
    expect(_count(src, '没在监听'), 1);
    expect(_count(src, '监听没起来'), 2);
    expect(_count(src, '监听没启动'), 1);
    expect(_count(src, '监听没能启动'), 2);
    expect(_count(src, '重新开启监听'), 2);
  });

  test('the two multi-监听 lines, whole', () {
    final src = _lib();
    expect(
      _count(
        src,
        '对方那台手机没在监听：它可能已经离开了“请求协助”页面，或者那页的监听没起来。让对方回到那页、看一眼有没有报监听没启动，再试一次。',
      ),
      1,
    );
    expect(_count(src, '监听没起来，这个码现在连不上，先点下面的「重新开启监听」。'), 1);
  });
}
