// v0.6.392 third-order cross-surface pass #179: the '左滑'
// wording — 3 occurrences, one meaning: swipe left to delete
// one row. Two identical history footers (host side and guest
// side) plus one recent-devices hint. All three were already
// pinned line by line by earlier passes (history_empty,
// join_page, address_wording, delete_wording); this pass
// pins only the total and the split.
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
  test('total: 3 左滑 across the library', () {
    expect(_count(_lib(), '左滑'), 3);
  });

  test('history footers: 左滑可删单条。 x2', () {
    final src = _lib();
    expect(_count(src, '左滑可删单条。'), 2);
  });

  test('recent devices hint: 左滑删除 x1', () {
    final src = _lib();
    expect(_count(src, '左滑删除'), 1);
  });
}
