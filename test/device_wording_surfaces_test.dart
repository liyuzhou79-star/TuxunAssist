// v0.6.361 third-order cross-surface pass #148: the '设备'
// wording — 18 occurrences, one meaning: the peer phone on
// the LAN (or its leftover record). Three spots were
// unpinned before this pass (the join-page '附近设备'
// title, the diagnostics '附近设备：…' line, the '已选设备'
// comment); the other fifteen were already pinned by peer,
// address/search, clear, delete, input, dialog_labels/
// dialog_title, report_faces, and join_page.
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
  test('total: 18 设备 across the library', () {
    expect(_count(_lib(), '设备'), 18);
  });

  test('peer fallback seven, nearby three plus one with 的', () {
    final src = _lib();
    expect(_count(src, '对方设备'), 7);
    expect(_count(src, '附近设备'), 3);
    expect(_count(src, '附近的设备'), 1);
  });

  test('records, selected, and the nickname title', () {
    final src = _lib();
    expect(_count(src, '清除最近设备？'), 1);
    expect(_count(src, '删除这条设备记录？'), 1);
    expect(_count(src, '刚刚扫码的设备'), 1);
    expect(_count(src, '已选设备'), 3);
    expect(_count(src, '设备备注名'), 1);
  });
}
