// v0.6.382 third-order cross-surface pass #169: the '扫码'
// wording — 15 occurrences, one meaning: scan the pairing QR
// with a camera to report a number (扫码报号, v0.6.204). The
// total 15 was never pinned before: the visible faces were
// pinned only piecemeal by report_faces / scanner / own_ip /
// connect / device / number tests, and the 8 comment lines
// were never pinned at all. This pass pins the total and the
// 8 comment lines line by line. Counts are occurrences;
// visible faces sit on separate lines except where noted.
// (session_pages:1896 '或扫码连接' is one line; the
// subtitle at main:1276 is '扫码连接时用。'.)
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
  test('total: 15 扫码 across the library', () {
    expect(_count(_lib(), '扫码'), 15);
  });

  test('newly pinned: the 8 扫码报号 comment lines, line by line', () {
    final src = _lib();
    expect(_count(src, 'Takes the pending 扫码报号 deep link'), 1);
    expect(_count(src, 'compared against the 扫码报号 visitor'), 1);
    expect(_count(src, '// 扫码报号 (v0.6.204): the report token'), 1);
    expect(_count(src, "Owns the 扫码报号 server's lifecycle"), 1);
    expect(_count(src, '扫码报号 deep link, which carries an address'), 1);
    expect(_count(src, '扫码报号 (v0.6.204, user-directed)'), 1);
    expect(_count(src, 'docs/INTERACTION.md 扫码报号设计'), 1);
    expect(_count(src, 'A 扫码报号 deep link may have opened the app'), 1);
  });

  test('split: 扫码报号 x10, visible faces x6, subtitle x1', () {
    final src = _lib();
    expect(_count(src, '扫码报号'), 10);
    expect(_count(src, '或扫码连接'), 1);
    expect(_count(src, "Text('扫码报号',"), 1);
    expect(_count(src, '扫码报号暂时不可用。'), 1);
    expect(_count(src, '刚刚扫码的设备'), 1);
    expect(_count(src, '刚刚扫码的就是这台。'), 1);
    expect(_count(src, "label: const Text('扫码')"), 1);
    expect(_count(src, '扫码连接时用。'), 1);
  });
}
