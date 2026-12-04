// v0.6.372 third-order cross-surface pass #159: the '发现'
// wording — 5 occurrences, one meaning: LAN discovery
// (NSD/mDNS) finding the other device — whether it found
// anything and what state it is in. Four were already
// pinned: the search-face line by lan_test, the settings
// diagnostics by broadcast_wording/error_wording, and the
// home subtitle by lan_wording. The session-page
// diagnostic '发现：' was unpinned and is newly pinned by
// this pass.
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
  test('total: 5 发现 across the library', () {
    expect(_count(_lib(), '发现'), 5);
  });

  test('search face and home subtitle: one each', () {
    final src = _lib();
    expect(_count(src, '已发现'), 1);
    expect(_count(src, '发现局域网里的对方设备'), 1);
  });

  test('diagnostics: status, error code, session line', () {
    final src = _lib();
    expect(_count(src, '发现状态：'), 1);
    expect(_count(src, '发现错误码：'), 1);
    expect(_count(src, '发现：'), 1);
  });
}
