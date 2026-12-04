// v0.6.387 third-order cross-surface pass #174: the '采集'
// wording — 3 occurrences, one meaning: the screen-capture
// job starting / running. Two sites: the start message
// (main:983) and the live counter line (main:1170, two
// occurrences on one line). No wording test ever counted
// 采集 before; the 1170 line was pinned by #173 for its 帧,
// not for 采集. This pass pins the total and the 983 line;
// the 1170 occurrences are counted in the split, not
// re-pinned as a line.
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
  test('total: 3 采集 across the library', () {
    expect(_count(_lib(), '采集'), 3);
  });

  test('newly pinned: the start message, line by line', () {
    final src = _lib();
    expect(_count(src, "'采集已启动。'"), 1);
  });

  test('split: start x1, counter line x2', () {
    final src = _lib();
    expect(_count(src, '采集已启动。'), 1);
    expect(_count(src, '采集中'), 1);
    expect(_count(src, '已采集'), 1);
  });
}
