// v0.6.330 third-order cross-surface pass #117: the '停止'
// wording — 16 occurrences. Three kinds of stop, each saying its
// own thing: user stop (notification / floating bar), system stop
// (the system took the projection back), retry stop (search /
// broadcast gave up retrying). '已停止重试' never describes a
// session stop. '停止共享' is the session-ending action; the
// bare '停止' button belongs to the capture-check page only.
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
  test('total: 16 停止 across the library', () {
    expect(_count(_lib(), '停止'), 16);
  });

  test('stop reasons: user and system, one each', () {
    final src = _lib();
    expect(_count(src, '用户停止'), 1);
    // '系统停止' as a substring is 2: the reason label, plus inside
    // the stopped-face sentence '共享已被系统停止，点按钮重新开始。'.
    expect(_count(src, '系统停止'), 2);
    expect(_count(src, "return '系统停止';"), 1);
    expect(_count(src, '上次停止原因'), 1);
  });

  test('retry stop: two pure sentences, one doc quote, NSD pair', () {
    final src = _lib();
    for (final s in [
      '搜索失败（错误 \$error），已停止重试，点「重新搜索」再试。',
      '广播失败（错误 \$error），已停止重试，可点「重新广播」再试。',
    ]) {
      expect(_count(src, s), 1, reason: s);
    }
    expect(_count(src, '失败，已停止重试'), 3);
    expect(_count(src, '已停止重试'), 5);
  });

  test('auto search stopped: once', () {
    expect(_count(_lib(), '自动搜索已停止，也可在下面填地址。'), 1);
  });

  test('banner, system-stop prompt, fraud page: once each', () {
    final src = _lib();
    for (final s in [
      '通知栏有“停止共享”，随时可断开。',
      '共享已被系统停止，点按钮重新开始。',
      '您可以随时点停止，立刻断开。',
    ]) {
      expect(_count(src, s), 1, reason: s);
    }
  });

  test('capture-check stop button and settings subtitles: once each', () {
    final src = _lib();
    expect(_count(src, "const Text('停止')"), 1);
    for (final s in [
      '会话提示和停止通知。',
      '不开也能用，开了多一个悬浮停止条。',
    ]) {
      expect(_count(src, s), 1, reason: s);
    }
  });

  test('banner comment: notification stop still ends directly', () {
    expect(_count(_lib(), '停止共享 still does'), 1);
  });
}
