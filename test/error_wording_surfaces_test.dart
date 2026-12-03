// v0.6.338 third-order cross-surface pass #126: the '错误'
// wording — 7 occurrences. Error means only an error code or
// an error count: which code, how many wrong tries. It never
// swaps with '失败' (which names the failed outcome — the four
// pure-function lines pair both words in one sentence, 失败 for
// the result and 错误 $error for the code behind it). The two
// diagnostics lines are bare codes next to their status lines,
// and the pairing line is a count.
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
  test('total: 7 错误 across the library', () {
    expect(_count(_lib(), '错误'), 7);
  });

  test('pure functions: four lines, one code slot each', () {
    final src = _lib();
    expect(_count(src, r'（错误 $error）'), 4);
    for (final s in [
      r"'搜索失败（错误 $error），正在重试…'",
      r"'搜索失败（错误 $error），已停止重试，点「重新搜索」再试。'",
      r"'广播失败（错误 $error），正在重试…'",
      r"'广播失败（错误 $error），已停止重试，可点「重新广播」再试。'",
    ]) {
      expect(_count(src, s), 1, reason: s);
    }
  });

  test('diagnostics: broadcast and discovery codes, once each', () {
    final src = _lib();
    expect(_count(src, '广播错误码：'), 1);
    expect(_count(src, '发现错误码：'), 1);
  });

  test('pairing locked line: once', () {
    expect(
      _count(_lib(), '错误次数太多，这个配对码已锁定，请重新生成。'),
      1,
    );
  });
}
