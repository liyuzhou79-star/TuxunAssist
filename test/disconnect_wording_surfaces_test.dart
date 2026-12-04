// v0.6.332 third-order cross-surface pass #120: the '断开'
// wording — 13 occurrences. Disconnect means only the connection
// itself going away: the peer is gone, or the user taps the action
// that ends it. It never swaps with '停止' (an action stopping)
// or '结束' (the session being over). The host's two banner
// buttons open the stop menu (freeze first, since v0.6.205); the
// controller's button and icon disconnect directly. v0.6.353 adds
// the thirteenth: the diagnostics label '对方已断开' for a
// connect-phase refusal (no hello ever arrived).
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
  test('total: 13 断开 across the library', () {
    expect(_count(_lib(), '断开'), 13);
  });

  test('pure function: peer disconnected, twice', () {
    expect(_count(_lib(), '对方已断开连接。'), 2);
  });

  test('buttons: 断开连接 x3, icon tooltip 断开 x1', () {
    final src = _lib();
    expect(_count(src, "const Text('断开连接')"), 3);
    expect(_count(src, "tooltip: '断开'"), 1);
  });

  test('prompts: banner, fraud page, about page, once each', () {
    final src = _lib();
    for (final s in [
      '通知栏有“停止共享”，随时可断开。',
      '您可以随时点停止，立刻断开。',
      '共享时有常驻通知，被协助的一方随时可以断开。',
    ]) {
      expect(_count(src, s), 1, reason: s);
    }
  });

  test('stale frame line and banner comments: once each', () {
    final src = _lib();
    expect(_count(src, '画面几秒没更新：可能屏幕没变化，也可能已断开。'), 1);
    expect(_count(src, '断开连接 button and by the floating bar'), 1);
    expect(_count(src, '断开连接 steps back to the'), 1);
  });

  test('diagnostics label: peer refused, once (v0.6.353)', () {
    // Bare '对方已断开' would also match inside '对方已断开连接。'
    // (x2), so the label is pinned with its assignment form.
    expect(_count(_lib(), "label = '对方已断开';"), 1);
  });
}
