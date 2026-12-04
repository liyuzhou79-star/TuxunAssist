// v0.6.340 third-order cross-surface pass #128: the '搜索'
// wording — 10 occurrences. Search means only discovering
// devices: finding nearby devices, how the search is going,
// what to do when it fails. It never means searching files
// or records. It pairs with 广播 (#129): search looks inward
// for others, broadcast announces this device outward, and
// the two pure functions are twins. The failedFinal sentence
// names the 重新搜索 button, and the button performs it.
// v0.6.353 adds the tenth: the unreachable triage sentence
// quotes the 重新搜索 button too.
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
  test('total: 10 搜索 across the library', () {
    expect(_count(_lib(), '搜索'), 10);
  });

  test('discoveryStatusText: three states, four occurrences', () {
    final src = _lib();
    expect(_count(src, r"'搜索失败（错误 $error），正在重试…'"), 1);
    expect(
      _count(src, r"'搜索失败（错误 $error），已停止重试，点「重新搜索」再试。'"),
      1,
    );
    expect(_count(src, r"'正在搜索 · 已发现 $foundCount 台'"), 1);
    // 355 + 358 + the empty line 405.
    expect(_count(src, '搜索失败'), 3);
    // Quoted in the failedFinal sentence + the button label +
    // the v0.6.353 unreachable triage sentence.
    expect(_count(src, '重新搜索'), 3);
  });

  test('discoveryEmptyText: three lines, one manual way back each', () {
    final src = _lib();
    expect(_count(src, "'搜索失败，正在自动重试，也可在下面填地址。'"), 1);
    expect(_count(src, "'自动搜索已停止，也可在下面填地址。'"), 1);
    expect(_count(src, "'正在搜索附近设备，也可在下面填地址。'"), 1);
    expect(_count(src, '也可在下面填地址。'), 3);
    // The only 自动-prefixed search wording in the library.
    expect(_count(src, '自动搜索'), 1);
  });

  test('button label and diagnostics tail: once each', () {
    final src = _lib();
    expect(_count(src, "const Text('重新搜索')"), 1);
    // Bare 搜索中: the only form without 正在.
    expect(_count(src, '搜索中'), 1);
  });
}
