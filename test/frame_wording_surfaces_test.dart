// v0.6.386 third-order cross-surface pass #173: the '帧'
// wording — 5 occurrences, one meaning: the picture is
// captured and sent frame by frame. Groups: a diagnostics
// count (settings:387), a frame-rate pair (history:440/441),
// two live counters (session_pages:4367, main:1170). No
// wording test mentioned 帧 before; the fps pair was pinned
// by history/number-format tests and the other three lines by
// capture-status / host-top / share / send tests — only the
// main:1170 counter line was never pinned, and it is newly
// pinned here line by line. (main:1170 also holds 采集 ×2;
// that word belongs to pass #174 and is not counted here.)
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
  test('total: 5 帧 across the library', () {
    expect(_count(_lib(), '帧'), 5);
  });

  test('newly pinned: the capture counter line, line by line', () {
    final src = _lib();
    expect(_count(src, r"'采集中，已采集 $_frames 帧。'"), 1);
  });

  test('split: 抓屏帧数 x1, 帧/秒 x2, live counters x2', () {
    final src = _lib();
    expect(_count(src, '抓屏帧数'), 1);
    expect(_count(src, '帧/秒'), 2);
    expect(_count(src, '共享中，已发送'), 1);
    expect(_count(src, '采集中，已采集'), 1);
  });
}
