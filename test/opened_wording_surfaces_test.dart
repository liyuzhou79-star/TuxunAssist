// v0.6.421 third-order cross-surface pass #208: the bare '开了'
// wording — 7 occurrences in three groups: 不开也能用，开了 x4,
// 对方打开了 x2, 已经离开了 x1. 开了 means only what changes
// after something is turned on — optional switches on is steadier,
// the peer opened a listed app. No total census for bare '开了'
// existed before. This pass pins only the total and the three-way
// split. Note: the lan line is a fragment — '开了' inside
// '已经离开了' — recorded honestly as a fragment, not an
// independent wording. Note: open_wording is taken by '打开' —
// this file is opened_wording.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n');

String _file(String name) => File('lib/$name').readAsStringSync();

int _count(String region, String needle) =>
    needle.allMatches(region).length;

void main() {
  test('total: 7 开了 across the library', () {
    expect(_count(_lib(), '开了'), 7);
  });

  test('split: 不开也能用，开了 x4, 对方打开了 x2, 已经离开了 x1', () {
    final src = _lib();
    expect(_count(src, '不开也能用，开了'), 4);
    expect(_count(src, '对方打开了'), 2);
    expect(_count(src, '已经离开了'), 1);
  });

  test('the two 对方打开了 lines', () {
    final src = _lib();
    expect(_count(src, r'对方打开了「$name」'), 1);
    expect(_count(src, '对方打开了不可见的应用'), 1);
  });

  test('the file split', () {
    expect(_count(_file('main.dart'), '开了'), 4);
    expect(_count(_file('session_pages.dart'), '开了'), 2);
    expect(_count(_file('lan_session.dart'), '开了'), 1);
  });
}
