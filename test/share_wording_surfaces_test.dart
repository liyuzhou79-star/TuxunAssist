// v0.6.331 third-order cross-surface pass #118: the '共享'
// wording — 18 occurrences. 共享 means screen sharing (the system
// recording), never the system share sheet — that is 分享 (#111).
// Four groups, each saying its own thing: start/running, paused,
// prompts, settings — plus two doc comments. The sensitive-app
// pause line is deliberately a pair (one per face); the list-hidden
// line stays host-only by ruling (v0.6.206).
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
  test('total: 18 共享 across the library', () {
    expect(_count(_lib(), '共享'), 18);
  });

  test('start/running: 开始共享 x4, running line x1', () {
    final src = _lib();
    expect(_count(src, '开始共享'), 4);
    expect(_count(src, '共享中，已发送'), 1);
  });

  test('paused: list once, sensitive literal x3, system-paused once', () {
    final src = _lib();
    expect(_count(src, '名单应用已暂停共享'), 1);
    expect(_count(src, '敏感应用已暂停共享'), 3);
    expect(_count(src, '对方的屏幕共享被系统暂停，等对方重新开始。'), 1);
  });

  test('prompts: banner, stopped face, fraud page, about pair', () {
    final src = _lib();
    for (final s in [
      '通知栏有“停止共享”，随时可断开。',
      '共享已被系统停止，点按钮重新开始。',
      '屏幕上方一直会显示“正在共享”，您可以随时点停止，立刻断开。',
      '每次共享都要系统弹窗同意，不能后台偷开。',
      '共享时有常驻通知，被协助的一方随时可以断开。',
    ]) {
      expect(_count(src, s), 1, reason: s);
    }
  });

  test('settings: quality and list subtitles, once each', () {
    final src = _lib();
    for (final s in [
      '越清晰流量越大，下次共享生效。',
      '名单内的应用不出现在共享画面里。',
    ]) {
      expect(_count(src, s), 1, reason: s);
    }
  });

  test('comments: sensitive-apps doc quote and banner note', () {
    final src = _lib();
    expect(_count(src, 'both sides show “敏感应用已暂停共享”'), 1);
    expect(_count(src, '停止共享 still does'), 1);
  });
}
