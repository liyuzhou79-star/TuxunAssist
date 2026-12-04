// v0.6.357 third-order cross-surface pass #144: the '检查'
// wording — 4 occurrences, all about one page: the
// permissions-check page. Every occurrence was already
// pinned by pass #130 (permission_wording_surfaces_test):
// the page name three times (home entry, AppBar title,
// quoted way back in the scanner error) and the loading
// line once. This pass re-verifies the total and the
// single meaning; it does not re-pin the breakdown.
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
  test('total: 4 检查 across the library', () {
    expect(_count(_lib(), '检查'), 4);
  });

  test('page name three times, loading line once', () {
    final src = _lib();
    expect(_count(src, '权限检查'), 3);
    expect(_count(src, '正在检查权限…'), 1);
  });
}
