// v0.6.351 third-order cross-surface pass #139: the '清除'
// wording — 13 occurrences. Clear means only one thing:
// wiping a whole group of records off this phone. Three
// clear dialogs (two history directions + recent devices),
// three section-header buttons, one shared style comment.
// Clear is group-wide; single-item delete is 删除 (#140).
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
  test('total: 13 清除 across the library', () {
    expect(_count(_lib(), '清除'), 13);
  });

  test('three dialog groups: titles and contents', () {
    final src = _lib();
    expect(_count(src, '清除协助记录？'), 2);
    expect(_count(src, '清除最近设备？'), 1);
    expect(_count(src, '只清除这台手机上「别人协助你」的记录。'), 1);
    expect(_count(src, '只清除这台手机上「你协助别人」的记录。'), 1);
    expect(_count(src, '只清除这台手机上的记录。'), 1);
    expect(_count(src, '只清除这台手机上'), 3);
  });

  test('six 清除 buttons: three dialog confirms, three section headers', () {
    final src = _lib();
    expect(_count(src, "Text('清除')"), 6);
  });

  test('shared style comment with #140, counted once', () {
    final src = _lib();
    expect(_count(src, '删除/清除'), 1);
  });
}
