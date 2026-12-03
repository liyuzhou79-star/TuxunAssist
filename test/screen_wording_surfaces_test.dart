// v0.6.328 third-order cross-surface pass #115: the '屏幕'
// wording — 16 occurrences. 屏幕 means only the physical screen
// being shared (this device's screen); 画面 is the content the
// other side sees. The two words never swap jobs; the single
// joined use ('对方的屏幕画面') is the image widget's semantic
// label, naming the picture of the other phone's screen.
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
  test('total: 16 屏幕 across the library', () {
    expect(_count(_lib(), '屏幕'), 16);
  });

  test('keep-awake setting: title, subtitle and status line', () {
    final src = _lib();
    // The bare label sits in two places (title + status line prefix);
    // the status line alone carries the trailing colon.
    expect(_count(src, '会话时保持屏幕常亮'), 2);
    expect(_count(src, '会话时保持屏幕常亮：'), 1);
    expect(_count(src, '会话时屏幕不自动熄灭。'), 1);
  });

  test('share start/stop: button x2, system-paused line x1', () {
    final src = _lib();
    expect(_count(src, "const Text('开始共享屏幕')"), 2);
    expect(_count(src, '对方的屏幕共享被系统暂停，等对方重新开始。'), 1);
  });

  test('request card, scanner and semantic label: once each', () {
    final src = _lib();
    for (final s in [
      '同意后能看您的屏幕并操作。',
      '将对方屏幕上的配对二维码放入框内',
      '对方的屏幕画面',
    ]) {
      expect(_count(src, s), 1, reason: s);
    }
  });

  test('home entries: one per direction', () {
    final src = _lib();
    for (final s in [
      '看对方屏幕，帮对方操作。',
      '让对方看你的屏幕，帮你操作。',
    ]) {
      expect(_count(src, s), 1, reason: s);
    }
  });

  test('fraud page, about page and controller status: once each', () {
    final src = _lib();
    for (final s in [
      '不会让您装协助软件看屏幕，遇到就是诈骗。',
      '屏幕上方一直会显示“正在共享”，您可以随时点停止，立刻断开。',
      '局域网同屏协助：双方同意后才能看屏幕、帮操作。',
      '正在查看您的屏幕',
      '画面几秒没更新：可能屏幕没变化，也可能已断开。',
    ]) {
      expect(_count(src, s), 1, reason: s);
    }
  });
}
