// v0.6.403 third-order cross-surface pass #190: the bare '记录'
// wording — 21 occurrences in six groups: 协助记录 x12, the
// clear-this-phone sentences x3, the delete-this-record sentences
// x2, share-record x2, delete-device-record x1, the display-name
// record sentence x1. The phrase 协助记录 was already pinned as a
// phrase total (x12) by assist_record_wording; no bare-记录 total
// census existed before. This pass pins only the bare total and
// the six-way split. Note: '只删这台手机上的这条记录' must not be
// confused with the display-name sentence, which says the same
// shape with a name in the middle.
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
  test('total: 21 记录 across the library', () {
    expect(_count(_lib(), '记录'), 21);
  });

  test('split: assist records x12, clear x3, delete-this x2, share x2, device x1, named x1', () {
    final src = _lib();
    expect(_count(src, '协助记录'), 12);
    expect(_count(src, '只清除这台手机上'), 3);
    expect(_count(src, '只删这台手机上的这条记录'), 2);
    expect(_count(src, '分享记录'), 2);
    expect(_count(src, '删除这条设备记录'), 1);
    expect(_count(src, '「\${r.displayName}」记录'), 1);
  });

  test('repeated sentences: each pair x2', () {
    final src = _lib();
    expect(_count(src, '清除协助记录？'), 2);
    expect(_count(src, '已删除一条协助记录。'), 2);
    expect(_count(src, '还没有协助记录。'), 2);
    expect(_count(src, '删除这条协助记录？'), 2);
    expect(_count(src, '只删这台手机上的这条记录。'), 2);
    expect(_count(src, '分享记录'), 2);
  });

  test('the four one-off sentences, each x1', () {
    final src = _lib();
    expect(_count(src, '只清除这台手机上「别人协助你」的记录。'), 1);
    expect(_count(src, '只清除这台手机上「你协助别人」的记录。'), 1);
    expect(_count(src, '只清除这台手机上的记录。'), 1);
    expect(_count(src, '只删这台手机上的「\${r.displayName}」记录。'), 1);
  });
}
