// v0.6.312 third-order cross-surface pass #105: the dialog button
// labels — 16 AlertDialog dialogs plus the full-page fraud-warning
// page. Eleven of them have a '取消' button (8 session pages, 2
// settings, 1 fraud page); six dialogs have no cancel button and
// each has its own exit instead. No confirm button says '确定'
// anywhere in lib (0 occurrences); every confirm uses an action
// word (send / save / confirm / clear / delete / continue).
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
  test('eleven cancel buttons: 8 session pages, 2 settings, 1 fraud page',
      () {
    final src = _lib();
    expect(_count(src, "const Text('取消')"), 11);
    expect(
        _count(
            File('lib/session_pages.dart').readAsStringSync(),
            "const Text('取消')"),
        8);
    expect(
        _count(File('lib/settings_page.dart').readAsStringSync(),
            "const Text('取消')"),
        2);
    expect(
        _count(File('lib/main.dart').readAsStringSync(),
            "const Text('取消')"),
        1);
    // Two cancel sentences, one each — unquoted needles, both sit
    // inside longer literals.
    expect(_count(src, '对方已取消连接。'), 1);
    expect(_count(src, '这次接收已取消。'), 1);
    // No confirm button ever says '确定'.
    expect(_count(src, '确定'), 0);
  });

  test('dialog confirm words: one action word each', () {
    final src = _lib();
    expect(_count(src, "const Text('发送')"), 1);
    expect(_count(src, "const Text('确认')"), 1);
    // '继续' is the fraud page's confirm (not a dialog).
    expect(_count(src, "const Text('继续')"), 1);
    expect(_count(src, "const Text('删除')"), 3);
    // '保存': two dialog confirms (alias + set-PIN) and one inline
    // device-name row button in settings.
    expect(_count(src, "const Text('保存')"), 3);
    expect(
        _count(File('lib/settings_page.dart').readAsStringSync(),
            "const Text('保存')"),
        2);
    expect(
        _count(File('lib/session_pages.dart').readAsStringSync(),
            "const Text('保存')"),
        1);
    // '清除': three dialog confirms (two history clears + recent
    // devices) and three history-section header buttons.
    expect(_count(src, "const Text('清除')"), 6);
    expect(
        _count(File('lib/session_pages.dart').readAsStringSync(),
            "const Text('清除')"),
        6);
  });

  test('six dialogs without cancel each have their own exit', () {
    final src = _lib();
    // File offer: refuse / receive (the second '拒绝' is the
    // request-card inline button, not a dialog).
    expect(_count(src, "const Text('拒绝')"), 2);
    expect(_count(src, "const Text('接收')"), 1);
    // Shizuku launch prompt: not now / connect (the second '连接'
    // is the join page button).
    expect(_count(src, "const Text('暂不')"), 1);
    expect(_count(src, "const Text('连接')"), 2);
    expect(
        _count(File('lib/main.dart').readAsStringSync(),
            "const Text('连接')"),
        1);
    // Big QR: single close; list-hidden alert: single acknowledge.
    expect(_count(src, "const Text('关闭')"), 2);
    expect(_count(src, "const Text('知道了')"), 1);
    // Stop menu: three action buttons, no cancel. The second
    // '恢复协助' is the host page inline resume button.
    expect(_count(src, "const Text('暂停协助')"), 1);
    expect(_count(src, "const Text('结束协助')"), 1);
    expect(_count(src, "const Text('恢复协助')"), 2);
    // Big code dialog: copy / read aloud / close.
    expect(_count(src, "const Text('复制')"), 4);
    expect(_count(src, "const Text('朗读')"), 3);
  });

  test('dialog inventory: 16 showM3Dialog calls, 16 AlertDialogs', () {
    final src = _lib();
    // Calls carry a type argument, so the needle is 'showM3Dialog<';
    // the 17th occurrence is the definition in motion.dart.
    expect(_count(src, 'showM3Dialog<'), 17);
    expect(_count(src, 'AlertDialog('), 16);
    expect(
        _count(File('lib/session_pages.dart').readAsStringSync(),
            'showM3Dialog<'),
        12);
    expect(
        _count(File('lib/main.dart').readAsStringSync(),
            'showM3Dialog<'),
        1);
    expect(
        _count(File('lib/settings_page.dart').readAsStringSync(),
            'showM3Dialog<'),
        2);
    expect(
        _count(File('lib/countdown_ring.dart').readAsStringSync(),
            'showM3Dialog<'),
        1);
    expect(
        _count(
            File('lib/motion.dart').readAsStringSync(), 'showM3Dialog<'),
        1);
  });
}
