// v0.6.367 third-order cross-surface pass #154: the '二维码'
// wording — 5 occurrences, all in session_pages.dart, one
// meaning: the pairing code's QR code. Every occurrence is
// the fixed phrase '配对二维码' — never a bare '二维码'.
// Two show the code (semantics label + enlarge button), one
// is the wrong-code error, two are the scanner page (title +
// frame hint). All five were already pinned by
// pairing_code/code_presentation, scanner, and join_page;
// this pass pins the total and the group counts only.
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
  test('total: 5 二维码 across the library', () {
    expect(_count(_lib(), '二维码'), 5);
  });

  test('always the fixed phrase 配对二维码', () {
    final src = _lib();
    expect(_count(src, '配对二维码'), 5);
    expect(_count(src, '扫描配对二维码'), 1);
  });

  test('the remaining three one-offs', () {
    final src = _lib();
    expect(_count(src, '放大配对二维码'), 1);
    expect(_count(src, '不是 TuxunAssist 的配对二维码。'), 1);
    expect(_count(src, '将对方屏幕上的配对二维码放入框内'), 1);
  });
}
