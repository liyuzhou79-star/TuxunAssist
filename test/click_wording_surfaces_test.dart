// v0.6.368 third-order cross-surface pass #155: the '点击'
// wording — 5 occurrences (by occurrence, not by line:
// main.dart:1235 holds two in one ternary line), one
// meaning: a single tap (a remote tap, or a tap to test
// in diagnostics). The prompt at main.dart:268 is newly
// pinned here; the diagnostics trio was pinned by send
// (#145) and the status line by fingerprint (#152) — this
// pass pins the total, the groups, and 268 only.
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
  test('total: 5 点击 across the library', () {
    expect(_count(_lib(), '点击'), 5);
  });

  test('prompt: 远程点击 ×1 (main 268, newly pinned)', () {
    expect(
        _count(_lib(), '连接后，远程点击和按键会更稳。是否现在连接？'), 1);
  });

  test('diagnostics: 测试点击 ×3 (main 1235 ×2 + 1239 ×1)', () {
    final src = _lib();
    expect(_count(src, '测试点击'), 3);
    expect(_count(src, '测试点击已发送。'), 1);
    expect(_count(src, '测试点击发送失败。'), 1);
    expect(_count(src, '发送测试点击'), 1);
  });

  test('status line: 点=点击 ×1 (session_pages 5011)', () {
    expect(_count(_lib(), '点=点击，拖=滑动'), 1);
  });
}
