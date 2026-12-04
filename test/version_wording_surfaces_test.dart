// v0.6.390 third-order cross-surface pass #177: the '版本'
// wording — 4 occurrences, two meanings: this app's own
// version number (x2) and Shizuku's version (x2). Three of
// the four were already pinned (app_version_surfaces,
// diagnostics_surfaces, about_page_surfaces,
// shizuku_request_hint); the Shizuku failure hint
// (main:1020) was never pinned before — this pass pins it.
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
  test('total: 4 版本 across the library', () {
    expect(_count(_lib(), '版本'), 4);
  });

  test('this app: 版本 \$kAppVersion x2, two spellings', () {
    final src = _lib();
    expect(_count(src, '版本 \$kAppVersion'), 1);
    expect(_count(src, '版本：\$kAppVersion'), 1);
  });

  test('Shizuku: 太旧 x1, newly pinned failure hint x1', () {
    final src = _lib();
    expect(_count(src, 'Shizuku 版本太旧'), 1);
    expect(_count(src, '没启动成功，可能和 Shizuku 版本有关。'), 1);
  });
}
