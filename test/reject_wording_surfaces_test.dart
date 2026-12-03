// v0.6.334 third-order cross-surface pass #122: the '拒绝'
// wording — 6 occurrences. Refusal means only "the other side
// (or the system) said no" to a request: a file offer declined,
// an assist request declined, a file landing auto-refused, a
// connection refused, a Shizuku authorization denied before. It
// never swaps with '取消' (dismissing one's own dialog, doing
// nothing) or '暂不' (deferring). Both refusal buttons sit next
// to an accept button and are always the secondary style while
// the accept is the filled one.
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
  test('total: 6 拒绝 across the library', () {
    expect(_count(_lib(), '拒绝'), 6);
  });

  test('refusal buttons: two, one per request', () {
    expect(_count(_lib(), "child: const Text('拒绝')"), 2);
  });

  test('file sentences: peer refusal and auto-refusal, once each', () {
    final src = _lib();
    expect(_count(src, '文件没发出去：对方没确认或拒绝了。'), 1);
    expect(_count(src, '收到的文件和对方确认的不一致，已拒绝。'), 1);
  });

  test('connection fallback: 连接被拒绝 once', () {
    expect(_count(_lib(), '连接被拒绝。'), 1);
  });

  test('Shizuku denied hint: once', () {
    expect(
      _count(_lib(), '之前拒绝过授权，请在 Shizuku 里给 TuxunAssist 授权。'),
      1,
    );
  });
}
