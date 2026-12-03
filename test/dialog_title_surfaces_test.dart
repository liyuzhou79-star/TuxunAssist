// v0.6.323 third-order cross-surface pass #110: dialog titles —
// 16 dialogs, all through the single showM3Dialog door (1 definition
// + 16 calls), each one an AlertDialog (16), no second dialog route.
// Every title names its entry action. Two display dialogs (big code,
// big QR) deliberately carry no title — the code/QR is the content.
// Two title pairs are shared on purpose: the mirror-twin sections
// (host/guest) clear and delete with the same title; the clear bodies
// name the direction, the delete dialogs point at the row just swiped.
// One dialog has a dynamic title (pause/freeze follows state), and
// '已暂停协助' is the same name in all three paused faces.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n');

String _file(String name) =>
    File('lib/$name').readAsStringSync();

int _count(String region, String needle) =>
    needle.allMatches(region).length;

void main() {
  test('one door: 17 showM3Dialog (1 def + 16 calls), 16 AlertDialog', () {
    final src = _lib();
    expect(_count(src, 'showM3Dialog'), 17);
    expect(_count(src, 'Future<T?> showM3Dialog<T>'), 1);
    expect(_count(src, 'AlertDialog('), 16);
    expect(_count(src, 'showDialog('), 0);
    expect(_count(src, 'showGeneralDialog('), 0);
  });

  test('eleven titles appear once each', () {
    final src = _lib();
    for (final t in [
      '设置 PIN',
      '输入 PIN',
      '发文字给对方',
      '对方想发来文件',
      '清除最近设备？',
      '设备备注名',
      '删除这条设备记录？',
      '对方打开了不可见的应用',
      '检测到 Shizuku 正在运行',
      '协助已冻结',
    ]) {
      expect(_count(src, t), 1, reason: t);
    }
  });

  test('shared pairs: clear x2 and delete x2, bodies disambiguate', () {
    final src = _lib();
    expect(_count(src, '清除协助记录？'), 2);
    expect(_count(src, '删除这条协助记录？'), 2);
    expect(_count(src, '只清除这台手机上「别人协助你」的记录。'), 1);
    expect(_count(src, '只清除这台手机上「你协助别人」的记录。'), 1);
    expect(_count(src, '只删这台手机上的这条记录。'), 2);
  });

  test('dynamic title: one ternary, paused name shared three faces', () {
    final src = _lib();
    expect(
      _count(src, "title: Text(paused ? '已暂停协助' : '协助已冻结')"),
      1,
    );
    expect(_count(src, '已暂停协助'), 3);
  });

  test('display dialogs carry no title, each has one hint line', () {
    expect(_count(_file('countdown_ring.dart'), 'title:'), 0);
    final pages = _file('session_pages.dart');
    final start = pages.indexOf('class _BigQrDialog');
    final end = pages.indexOf('class ', start + 1);
    expect(_count(pages.substring(start, end), 'title:'), 0);
    expect(_count(_lib(), '念给对方听，或让对方照着输。'), 1);
    expect(_count(_lib(), '让对方打开「扫一扫」对准它。'), 1);
  });
}
