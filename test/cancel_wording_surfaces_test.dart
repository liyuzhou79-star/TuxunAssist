// v0.6.329 third-order cross-surface pass #116: the '取消'
// wording — 13 occurrences. Cancel does two jobs only: the dialog
// 取消 button (closes the current dialog, does nothing else) and
// the two peer-side sentences (peer cancelled the connection, the
// file never arrived so the receive was cancelled). It never swaps
// with '关闭' or '拒绝'. Button count cross-checked against the
// #105 dialog-buttons ledger; the two sentences against #112.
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
  test('total: 13 取消 across the library', () {
    expect(_count(_lib(), '取消'), 13);
  });

  test('cancel buttons: 11, cross-checked with #105', () {
    expect(_count(_lib(), "const Text('取消')"), 11);
  });

  test('peer-side cancel sentences: once each, cross-checked with #112', () {
    final src = _lib();
    for (final s in [
      '对方已取消连接。',
      '对方的文件没发过来，这次接收已取消。',
    ]) {
      expect(_count(src, s), 1, reason: s);
    }
  });
}
