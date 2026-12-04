// v0.6.364 third-order cross-surface pass #151: the '会话'
// wording — 7 occurrences, one meaning: this assist
// connection. Three are the keep-screen-on switch's three
// faces (title, subtitle, diagnostics line); the rest are the
// ended line, the key error (code-only), the notification row,
// and the battery row. Most occurrences were already pinned by
// settings, disconnect/end, and notification; this pass pins
// the total and the group counts only.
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
  test('total: 7 会话 across the library', () {
    expect(_count(_lib(), '会话'), 7);
  });

  test('keep-screen-on three faces', () {
    final src = _lib();
    expect(_count(src, '会话时保持屏幕常亮'), 2);
    expect(_count(src, '会话时屏幕不自动熄灭。'), 1);
  });

  test('the remaining four one-offs', () {
    final src = _lib();
    expect(_count(src, '对方连接中断，会话已结束。'), 1);
    expect(_count(src, '会话密钥尚未建立'), 1);
    expect(_count(src, '会话提示和停止通知。'), 1);
    expect(_count(src, '开了会话更不易被中断。'), 1);
  });
}
