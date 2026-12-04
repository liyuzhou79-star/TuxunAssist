// v0.6.352 third-order cross-surface pass #140: the '删除'
// wording — 11 occurrences. Delete means only one thing:
// removing one record off this phone. Three swipe-to-delete
// dialogs (two history directions + one recent device), three
// feedback lines, one list hint, one shared style comment.
// Delete is single-item; group-wide wipe is 清除 (#139).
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
  test('total: 11 删除 across the library', () {
    expect(_count(_lib(), '删除'), 11);
  });

  test('three swipe-to-delete dialogs: titles and buttons', () {
    final src = _lib();
    expect(_count(src, '删除这条协助记录？'), 2);
    expect(_count(src, '删除这条设备记录？'), 1);
    expect(_count(src, "Text('删除')"), 3);
  });

  test('feedback lines: two history, one device with name', () {
    final src = _lib();
    expect(_count(src, '已删除一条协助记录。'), 2);
    expect(_count(src, '已删除「'), 1);
  });

  test('list hint and shared style comment, counted once each', () {
    final src = _lib();
    expect(_count(src, '左滑删除'), 1);
    expect(_count(src, '删除/清除'), 1);
  });
}
