// v0.6.409 third-order cross-surface pass #196: the bare '再试'
// wording — 8 occurrences in four groups: 再试一次 x4,
// 稍后再试 x2, 重新搜索再试 x1, 重新广播再试 x1. The four
// 再试一次 sentences were already pinned by #194 (that was the
// bare '一次' total, not the bare '再试' total); retry_wording
// pins '重试' (#146), a different word. No total census for
// bare '再试' existed before. This pass pins only the total
// and the four-way split. Note: the queue grouped 659 + 721
// as '请稍后再试' x2, but 721 is '对方正忙，稍后再试。' —
// the shared needle is '稍后再试' x2, pinned that way.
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
  test('total: 8 再试 across the library', () {
    expect(_count(_lib(), '再试'), 8);
  });

  test('split: try again x4, try later x2, re-search x1, re-broadcast x1', () {
    final src = _lib();
    expect(_count(src, '再试一次'), 4);
    expect(_count(src, '稍后再试'), 2);
    expect(_count(src, '重新搜索」再试'), 1);
    expect(_count(src, '重新广播」再试'), 1);
  });

  test('the four try-again sentences, each x1', () {
    final src = _lib();
    expect(_count(src, '对方没有回应：请让对方在请求卡上点“同意”，然后再试一次。'), 1);
    expect(_count(src, '让对方回到那页、看一眼有没有报监听没启动，再试一次。'), 1);
    expect(_count(src, 'PIN 不对，再试一次。'), 1);
    expect(_count(src, '没开成功，再试一次。'), 1);
  });

  test('the four other try-again sentences, each x1', () {
    final src = _lib();
    expect(_count(src, '暂时连不上 Shizuku，请稍后再试。'), 1);
    expect(_count(src, '对方正忙，稍后再试。'), 1);
    expect(_count(src, '点「重新搜索」再试。'), 1);
    expect(_count(src, '可点「重新广播」再试。'), 1);
  });
}
