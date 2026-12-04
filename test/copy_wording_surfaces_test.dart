// v0.6.354 third-order cross-surface pass #141: the '复制'
// wording — 13 occurrences. Copy means only one thing:
// putting what's on screen onto the clipboard. Three
// pairing-code copy buttons (big-code dialog, host pairing
// card, demo pairing card) share one label, one icon and one
// feedback line; diagnostics copy names its object; the
// received-text card carries the only bare '已复制。'.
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
  test('total: 13 复制 across the library', () {
    expect(_count(_lib(), '复制'), 13);
  });

  test('four copy buttons share one label', () {
    expect(_count(_lib(), "Text('复制')"), 4);
  });

  test('feedback lines: three pairing, one diagnostics, one bare', () {
    final src = _lib();
    expect(_count(src, '配对码已复制。'), 3);
    expect(_count(src, '诊断信息已复制。'), 1);
    // '已复制。' also sits inside the two named lines above,
    // so the bare received-text line is the remainder:
    // 5 total minus 3 pairing minus 1 diagnostics = 1.
    expect(_count(src, '已复制。'), 5);
  });

  test('diagnostics entry names its object; shared comments once each', () {
    final src = _lib();
    expect(_count(src, '复制诊断信息'), 1);
    expect(_count(src, '复制 / 朗读'), 1);
    expect(_count(src, '复制/分享/大字/朗读'), 1);
    expect(_count(src, 'taps 复制'), 1);
  });
}
