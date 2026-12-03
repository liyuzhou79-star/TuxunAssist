// v0.6.341 third-order cross-surface pass #129: the '广播'
// wording — 11 occurrences. Broadcast means only this device
// announcing itself outward so others can discover it. It
// pairs with 搜索 (#128): search looks inward for others,
// broadcast reports this device outward, and the two pure
// functions are twins. The failedFinal sentence names the
// 重新广播 button, and the button performs it. In diagnostics
// broadcast always comes before discovery: this device first,
// others second.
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
  test('total: 11 广播 across the library', () {
    expect(_count(_lib(), '广播'), 11);
  });

  test('hostBroadcastText: five states, six occurrences', () {
    final src = _lib();
    expect(_count(src, r"'广播中 · 本机 IP ${ip ?? '…'}'"), 1);
    expect(_count(src, "'正在开启广播…'"), 1);
    expect(_count(src, r"'广播失败（错误 $error），正在重试…'"), 1);
    expect(
      _count(src, r"'广播失败（错误 $error），已停止重试，可点「重新广播」再试。'"),
      1,
    );
    expect(_count(src, "'广播未开启'"), 1);
    // 392 + 394.
    expect(_count(src, '广播失败'), 2);
    // Quoted in the failedFinal sentence + the button label.
    expect(_count(src, '重新广播'), 2);
  });

  test('diagnostics: status and code lines, broadcast before discovery', () {
    final src = _lib();
    expect(_count(src, "'广播状态："), 1);
    expect(_count(src, "'广播错误码："), 1);
    expect(_count(src, "'发现状态："), 1);
    expect(_count(src, "'发现错误码："), 1);
    expect(
      src.indexOf("'广播状态：") < src.indexOf("'发现状态："),
      isTrue,
    );
  });

  test('button label, card line and doc quote: once each', () {
    final src = _lib();
    expect(_count(src, "const Text('重新广播')"), 1);
    expect(_count(src, r"'广播：${_nsd"), 1);
    expect(_count(src, "('广播：失败，已停止重试')"), 1);
  });
}
