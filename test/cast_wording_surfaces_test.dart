// v0.6.383 third-order cross-surface pass #170: the '投屏'
// wording — 2 occurrences, one meaning: the capture
// self-check card on the diagnostics page (not casting to a
// TV or computer — the app has no such feature). Both sit on
// the same card: the title (main:1164) and the button
// (main:1179). The button was already pinned by start_wording
// (cross-checked, not re-pinned); the title was never pinned
// and is newly pinned here line by line.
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
  test('total: 2 投屏 across the library', () {
    expect(_count(_lib(), '投屏'), 2);
  });

  test('newly pinned: diagnostics card title, line by line', () {
    final src = _lib();
    expect(_count(src, "Text('投屏',"), 1);
  });

  test('split: title x1, verify button x1', () {
    final src = _lib();
    expect(_count(src, "Text('投屏',"), 1);
    expect(_count(src, "const Text('开始投屏验证')"), 1);
  });
}
