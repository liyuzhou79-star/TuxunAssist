// v0.6.333 third-order cross-surface pass #121: the '暂停'
// wording — 13 occurrences. Pause means only "stopped for now,
// can resume": the owner tapped pause, a listed app opened, a
// sensitive app came to the foreground, or the system took the
// capture back. It never swaps with '停止' (an action stopped,
// needs a restart), '结束' (the session being over) or '断开'
// (the connection itself gone). The three paused faces share one
// name ('已暂停协助'); the host names the mechanism for a listed
// app while the controller stays neutral, but both sides name a
// sensitive app.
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
  test('total: 13 暂停 across the library', () {
    expect(_count(_lib(), '暂停'), 13);
  });

  test('paused faces: 已暂停协助 x3, 对方已暂停协助 x1', () {
    final src = _lib();
    expect(_count(src, '已暂停协助'), 3);
    expect(_count(src, '对方已暂停协助'), 1);
    expect(_count(src, '暂停协助'), 4);
  });

  test('pause button: one 暂停协助 button, stop-menu title ternary', () {
    final src = _lib();
    expect(_count(src, "child: const Text('暂停协助')"), 1);
    expect(
      _count(src, "title: Text(paused ? '已暂停协助' : '协助已冻结')"),
      1,
    );
  });

  test('sharing paused: 已暂停共享 x4, sensitive x3, listed x1', () {
    final src = _lib();
    expect(_count(src, '已暂停共享'), 4);
    expect(_count(src, '敏感应用已暂停共享'), 3);
    expect(_count(src, '名单应用已暂停共享'), 1);
  });

  test('listed-app alerts: 画面已暂停 x2, one sentence each', () {
    final src = _lib();
    expect(_count(src, '画面已暂停'), 2);
    expect(_count(src, '对方打开了「\$name」，画面已暂停。'), 1);
    expect(_count(src, '在你的名单里，画面已暂停，对方看不到。'), 1);
  });

  test('system pause, settings subtitle, overlay comment: once each', () {
    final src = _lib();
    expect(
      _count(src, '对方的屏幕共享被系统暂停，等对方重新开始。'),
      1,
    );
    expect(_count(src, '不开也能用，开了敏感应用自动暂停。'), 1);
    expect(_count(src, 'paused shows 已暂停 · 点按恢复'), 1);
  });
}
