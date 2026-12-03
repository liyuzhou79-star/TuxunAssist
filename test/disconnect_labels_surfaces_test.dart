// v0.6.306 third-order cross-surface pass #99: disconnect/stop labels
// — three in-page '断开连接' buttons (host row twice via the stop menu,
// controller bottom button direct), one controller AppBar stop icon
// (tooltip '断开'), the native floating bar's two faces, and the
// notification's '停止共享' title/text/action set. Menu-style and
// direct-stop paths never mix. '对方已断开连接。' is pinned by #58/#69
// and only referenced here.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

int _count(String region, String needle) =>
    needle.allMatches(region).length;

void main() {
  test('in-page buttons: three 断开连接 labels, two routes', () {
    final pages = File('lib/session_pages.dart').readAsStringSync();
    expect(_count(pages, "'断开连接'"), 3);
    expect(_count(pages, "label: const Text('断开连接')"), 3);
    expect(_count(pages, 'onPressed: _openStopMenu,'), 2);
    expect(_count(pages, 'onPressed: _disconnect,'), 2);
    expect(_count(pages, "tooltip: '断开'"), 1);
  });

  test('peer-gone sentence stays pinned elsewhere, only referenced', () {
    final pages = File('lib/session_pages.dart').readAsStringSync();
    final lan = File('lib/lan_session.dart').readAsStringSync();
    expect(_count(pages, "'对方已断开连接。'"), 1);
    expect(_count(lan, "'对方已断开连接。'"), 1);
  });

  test('floating bar: two faces, two code sites each plus one doc line',
      () {
    final kt = File(
            'android/app/src/main/kotlin/com/tuxunassist/android/CaptureService.kt')
        .readAsStringSync();
    expect(_count(kt, '正在共享 · 点此断开'), 3);
    expect(_count(kt, '已暂停 · 点按恢复'), 3);
    expect(
        _count(
            kt,
            'text = if (overlayPausedFace) "已暂停 · 点按恢复" else "正在共享 · 点此断开"'),
        1);
    expect(
        _count(
            kt,
            'label.text = if (paused) "已暂停 · 点按恢复" else "正在共享 · 点此断开"'),
        1);
  });

  test('notification stop set and the remaining singletons', () {
    final kt = File(
            'android/app/src/main/kotlin/com/tuxunassist/android/CaptureService.kt')
        .readAsStringSync();
    expect(_count(kt, 'TuxunAssist 正在共享屏幕'), 1);
    expect(_count(kt, '点“停止共享”可立刻断开'), 1);
    expect(_count(kt, '"停止共享", stopPending'), 1);
    final main = File('lib/main.dart').readAsStringSync();
    expect(_count(main, "const Text('停止')"), 1);
    expect(_count(main, '随时点停止，立刻断开'), 1);
    final nb = File('lib/native_bridge.dart').readAsStringSync();
    expect(_count(nb, "'用户停止'"), 1);
    expect(_count(nb, "'系统停止'"), 1);
  });
}
