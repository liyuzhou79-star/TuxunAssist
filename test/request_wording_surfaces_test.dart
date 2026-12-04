// v0.6.378 third-order cross-surface pass #165: the '请求'
// wording — 14 occurrences, one meaning: asking the peer or
// the system for an action (assistance, authorization,
// consent). One was unpinned and is newly pinned by this
// pass: the entry-path comment (main:202, 'The 请求协助
// entry path'). The rest were already pinned by
// connect_failure, lan, peer, consent, record_role, home,
// appbar, permissions, shizuku_request_hint, and
// authorization tests (cross-checked, not re-pinned here
// except as census counts). Counts are occurrences; all
// fourteen sit on separate lines.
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
  test('total: 14 请求 across the library', () {
    expect(_count(_lib(), '请求'), 14);
  });

  test('newly pinned: entry-path comment', () {
    final src = _lib();
    expect(_count(src, 'The 请求协助 entry path'), 1);
  });

  test('groups: 请求协助, 请求授权, 协助请求, 请求卡', () {
    final src = _lib();
    expect(_count(src, '请求协助'), 8);
    expect(_count(src, '请求授权'), 3);
    expect(_count(src, '协助请求'), 2);
    expect(_count(src, '请求卡'), 1);
  });
}
