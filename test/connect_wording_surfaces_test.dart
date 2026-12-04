// v0.6.373 third-order cross-surface pass #160: the '连接'
// wording — 36 occurrences, one meaning: the session
// connection between the two phones — connected,
// disconnected, failed, reconnecting. The Shizuku group
// (5) is the only exception: connecting the local injection
// layer, not the two phones. Two were unpinned and are newly
// pinned by this pass: the session-page status line
// '已加密连接' and the picked-address-follow comment
// ('连接 would dial the'). Everything else was already
// pinned by disconnect/failure/ongoing/consent/reconnect/
// cancel/file/scanner/input/join_page/click/dialog_buttons/
// reminder_wording tests (cross-checked, not re-pinned here
// except as census counts). Counts are occurrences, not
// lines: lan_session:260 and main:268 each hold 2.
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
  test('total: 36 连接 across the library', () {
    expect(_count(_lib(), '连接'), 36);
  });

  test('interrupt and disconnect: one wording per state', () {
    final src = _lib();
    expect(_count(src, '连接中断'), 3);
    expect(_count(src, '对方已断开连接。'), 2);
    expect(_count(src, "label: const Text('断开连接')"), 3);
    expect(_count(src, '断开连接 button'), 1);
    expect(_count(src, '断开连接 steps back'), 1);
  });

  test('failure: three triage rungs plus the generic line', () {
    final src = _lib();
    expect(_count(src, '连接超时'), 1);
    expect(_count(src, '把连接拦住了'), 1);
    expect(_count(src, '连接失败'), 2);
    expect(_count(src, '连接被拒绝'), 1);
    expect(_count(src, '对方已取消连接'), 1);
    expect(_count(src, '连接有问题'), 1);
  });

  test('waiting and connecting: one face per phase', () {
    final src = _lib();
    expect(_count(src, '等对方连接'), 4);
    expect(_count(src, '正在连接'), 1);
    // '连接中' alone would also match inside '连接中断' (×3):
    // pin the full button label instead.
    expect(_count(src, "Text('连接中…')"), 1);
    expect(_count(src, "const Text('连接')"), 2);
  });

  test('entry points and the two newly pinned lines', () {
    final src = _lib();
    expect(_count(src, '扫码连接'), 2);
    expect(_count(src, '输入连接信息'), 1);
    expect(_count(src, '将连接'), 1);
    expect(_count(src, '最近连接'), 1);
    expect(_count(src, '已加密连接'), 1);
    expect(_count(src, '启动时提醒连接 Shizuku'), 2);
    // One needle, two 连接 on the line (main:268).
    expect(
        _count(src, '连接后，远程点击和按键会更稳。是否现在连接？'), 1);
    expect(_count(src, '连接 would dial the'), 1);
  });
}
