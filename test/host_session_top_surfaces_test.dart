// v0.6.293 third-order cross-surface pass #86: the host session
// page top area — title bar, controller-name line, notification
// hint, action row, fingerprint line, sharing status lines. The
// three pause chips live in this region but their cross-page
// pairing is pass #88's pin, not this file's.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _region() {
  final src = File('lib/session_pages.dart').readAsStringSync();
  final state = src.indexOf('class _HostSessionPageState');
  final build =
      src.indexOf('Widget build(BuildContext context) {', state);
  final end = src.indexOf('class ControllerSessionPage', state);
  return src.substring(build, end);
}

int _count(String needle) => needle.allMatches(_region()).length;

void main() {
  test('title bar, controller-name line, notification hint', () {
    expect(_count('正在协助中'), 1);
    expect(_count('正在查看您的屏幕'), 1);
    expect(_count('通知栏有'), 1);
  });

  test('action row: resume, two disconnect labels, text, file', () {
    expect(_count('恢复协助'), 1);
    // Raw '断开连接' is 3 in the region: the third is a code comment.
    expect(_count("label: const Text('断开连接')"), 2);
    expect(_count('发文字'), 1);
    // Busy label shortened in v0.6.315 so the row fits one line.
    expect(_count('等确认'), 1);
    expect(_count('发文件'), 1);
  });

  test('fingerprint line: one', () {
    expect(_count('密钥指纹'), 1);
  });

  test('sharing status lines and start buttons', () {
    expect(_count('共享中，已发送'), 1);
    expect(_count('点按钮开始共享，系统会弹窗确认。'), 1);
    expect(_count('共享已被系统停止，点按钮重新开始。'), 1);
    expect(_count('开始共享屏幕'), 2);
  });
}
