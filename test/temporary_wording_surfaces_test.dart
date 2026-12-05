// v0.6.416 third-order cross-surface pass #203: the bare '暂时'
// wording — 4 occurrences, four different sentences, one each:
// 暂时连不上 Shizuku, iPhone 暂时只能查看号码, 扫码报号暂时不可用,
// 对方暂时点不了. 暂时 means only not-now-but-maybe-later —
// never permanently broken. No total census for bare '暂时'
// existed before. This pass pins only the total and the four
// sentences, each pinned whole.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n');

String _file(String name) => File('lib/$name').readAsStringSync();

int _count(String region, String needle) =>
    needle.allMatches(region).length;

void main() {
  test('total: 4 暂时 across the library', () {
    expect(_count(_lib(), '暂时'), 4);
  });

  test('the four sentences, each once', () {
    final src = _lib();
    expect(_count(src, '暂时连不上 Shizuku，请稍后再试。'), 1);
    expect(_count(src, 'iPhone 暂时只能查看号码，还不能被协助（需要安卓版 TuxunAssist）。'), 1);
    expect(_count(src, '扫码报号暂时不可用。'), 1);
    expect(_count(src, '对方暂时点不了。'), 1);
  });

  test('the file split', () {
    expect(_count(_file('native_bridge.dart'), '暂时'), 1);
    expect(_count(_file('scan_report.dart'), '暂时'), 1);
    expect(_count(_file('session_pages.dart'), '暂时'), 2);
  });
}
