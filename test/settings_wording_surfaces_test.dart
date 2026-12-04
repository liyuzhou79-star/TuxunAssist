// v0.6.389 third-order cross-surface pass #176: the '设置'
// wording — 4 occurrences, two meanings: the Settings page
// itself (noun, x2) and setting something up (verb, x2).
// All four were already pinned line by line by earlier passes
// (home_group_entries, home_page_surfaces, appbar_titles,
// dialog_title_surfaces, open_wording); this pass pins only
// the total and the noun/verb split.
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
  test('total: 4 设置 across the library', () {
    expect(_count(_lib(), '设置'), 4);
  });

  test('noun: the Settings page name x2', () {
    final src = _lib();
    expect(_count(src, "const Text('设置')"), 2);
  });

  test('verb: 设置 PIN x1, 打开无障碍设置 x1', () {
    final src = _lib();
    expect(_count(src, '设置 PIN'), 1);
    expect(_count(src, '打开无障碍设置'), 1);
  });
}
