// v0.6.247 third-order cross-surface pass #40: an
// fps value has ONE text shape. formatFps is
// defined once and called at all six presentation
// points (two live chips, four history renders);
// the only toStringAsFixed applied to an fps value
// anywhere in lib is the one inside formatFps
// itself (the other toStringAsFixed sites format
// byte sizes — formatBytes, #13). History renders
// share one guard (fps present and > 0), so
// fps-less legacy records omit the segment on
// every surface alike. The record stores the raw
// double (#39): formatting is presentation-only.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n');

int _count(String needle) => needle.allMatches(_lib()).length;

void main() {
  test('one formatter, six presentation calls', () {
    expect(_count('formatFps('), 7);
    expect(_count('String formatFps(double fps)'), 1);
  });

  test('no presentation point formats fps privately', () {
    // The only fps-shaped fixed-format lives inside
    // formatFps's own body.
    expect(_count('fps.toStringAsFixed'), 1);
  });

  test('history renders share one presence guard', () {
    expect(_count('r.fps != null && r.fps! > 0'), 4);
  });

  test('the formatter wording exists once as code', () {
    // '帧/秒' appears twice in text — the doc example
    // and the return itself; the return expression
    // is the single code site.
    expect(_count('toStringAsFixed(1)} 帧/秒'), 1);
  });
}
