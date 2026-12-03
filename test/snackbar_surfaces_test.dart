// v0.6.305 third-order cross-surface pass #98: SnackBar construction
// census — 14 constructions and 14 showSnackBar calls, one per
// construction; file transfer goes through the one _snack helper
// (1 definition, 8 calls); only three SnackBars carry an undo action;
// copy confirmations come in three fixed wordings.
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
  test('constructions: 14, one show per construction', () {
    final src = _lib();
    // Raw 'SnackBar(' is 28 because each showSnackBar( call contains
    // the substring; true constructions are the difference.
    expect(_count(src, 'SnackBar('), 28);
    expect(_count(src, 'showSnackBar('), 14);
    expect(_count(src, 'SnackBar(') - _count(src, 'showSnackBar('), 14);
    expect(_count(src, 'SnackBarAction('), 3);
  });

  test('constructions per file: 7 / 3 / 2 / 2', () {
    final pages = File('lib/session_pages.dart').readAsStringSync();
    final main = File('lib/main.dart').readAsStringSync();
    final ring = File('lib/countdown_ring.dart').readAsStringSync();
    final settings = File('lib/settings_page.dart').readAsStringSync();
    int constructions(String s) =>
        _count(s, 'SnackBar(') - _count(s, 'showSnackBar(');
    expect(constructions(pages), 7);
    expect(constructions(main), 3);
    expect(constructions(ring), 2);
    expect(constructions(settings), 2);
  });

  test('_snack helper: one definition, eight file-transfer calls', () {
    final pages = File('lib/session_pages.dart').readAsStringSync();
    expect(_count(pages, 'void _snack(String text)'), 1);
    expect(_count(pages, "_snack('"), 8);
    expect(_count(pages, "'读不到这个文件。'"), 1);
    expect(_count(pages, "'文件超过 4 MB，发不了。'"), 1);
    expect(_count(pages, "'文件已发送。'"), 1);
    expect(_count(pages, "'文件没发出去：对方没确认或拒绝了。'"), 1);
    expect(_count(pages, "'文件没发出去：连接有问题。'"), 1);
    expect(_count(pages, "'对方的文件没发过来，这次接收已取消。'"), 1);
    expect(_count(pages, "'收到的文件和对方确认的不一致，已拒绝。'"), 1);
    expect(_count(pages, "'文件保存失败。'"), 1);
  });

  test('undo trio and copy wordings in three fixed forms', () {
    final src = _lib();
    expect(_count(src, "'已删除一条协助记录。'"), 2);
    expect(_count(src, "'撤销'"), 3);
    expect(_count(src, "'配对码已复制。'"), 3);
    expect(_count(src, "'已复制。'"), 1);
    expect(_count(src, "'诊断信息已复制。'"), 1);
    expect(_count(src, 'SnackBar(content: Text(hint))'), 2);
    expect(_count(src, "'这台手机没有可用的语音朗读。'"), 1);
    expect(_count(src, "'对方未开启无障碍或 Shizuku，快捷键没生效。'"), 1);
    expect(_count(src, "'已保存。'"), 1);
  });
}
