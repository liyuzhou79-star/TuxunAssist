// v0.6.404 third-order cross-surface pass #191: the bare '手机'
// wording — 16 occurrences in five groups: 这台手机 x9, 两台手机
// x3, 对方那台手机 x2, 同一台手机 x1, 妈妈的手机 x1. The 16 were
// only ever piecemeal-pinned by earlier passes; no total census
// existed before. This pass pins only the total and the five-way
// split. Note: session_pages 2961 carries two 手机 on one line
// （同一台 + 两台） — count occurrences, not lines.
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
  test('total: 16 手机 across the library', () {
    expect(_count(_lib(), '手机'), 16);
  });

  test('split: this phone x9, two phones x3, peer phone x2, same phone x1, mum x1', () {
    final src = _lib();
    expect(_count(src, '这台手机'), 9);
    expect(_count(src, '两台手机'), 3);
    expect(_count(src, '对方那台手机'), 2);
    expect(_count(src, '同一台手机'), 1);
    expect(_count(src, '妈妈的手机'), 1);
  });

  test('the this-phone one-offs, each x1', () {
    final src = _lib();
    expect(_count(src, '这台手机还没装 Shizuku。'), 1);
    expect(_count(src, '这台手机没有可用的语音朗读。'), 1);
    expect(_count(src, '对方看到的这台手机的名字。'), 1);
    expect(_count(src, '比如：妈妈的手机'), 1);
  });

  test('the two-phone lines, each x1', () {
    final src = _lib();
    expect(
      _count(src, '同一台手机一般搜不到自己，是系统限制；两台手机才能互搜。'),
      1,
    );
    expect(_count(src, '两台手机连的是同一个 Wi-Fi'), 1);
    expect(_count(src, '请确认两台手机在同一个局域网'), 1);
  });
}
