// v0.6.414 third-order cross-surface pass #201: the bare '附近'
// wording — 4 occurrences in three groups: 正在搜索附近设备 x1,
// 附近设备 x2, 附近的设备 x1. 附近 means only the phone next to
// you that can connect — searching, the found list, the switch
// state. No total census for bare '附近' existed before. This
// pass pins only the total and the three-way split. Note:
// '附近的设备' does NOT contain '附近设备' — pin it as a whole
// sentence; discovery_wording pins '发现', not '附近'.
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
  test('total: 4 附近 across the library', () {
    expect(_count(_lib(), '附近'), 4);
  });

  test('split: 附近设备 x3, 附近的设备 x1', () {
    final src = _lib();
    expect(_count(src, '附近设备'), 3);
    expect(_count(src, '附近的设备'), 1);
  });

  test('the searching line and the title line', () {
    final src = _lib();
    expect(_count(src, '正在搜索附近设备，也可在下面填地址。'), 1);
    expect(_count(src, "title: '附近设备'"), 1);
  });

  test('the switch line and the file split', () {
    final src = _lib();
    expect(_count(src, '附近设备：'), 1);
    expect(_count(_file('lan_session.dart'), '附近'), 1);
    expect(_count(_file('main.dart'), '附近'), 1);
    expect(_count(_file('session_pages.dart'), '附近'), 1);
    expect(_count(_file('settings_page.dart'), '附近'), 1);
  });
}
