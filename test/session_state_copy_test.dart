// v0.6.209 third-order cross-surface pass #2: a session
// state is ONE fact, and every surface that states it —
// the host banner/status card/stop menu, the controller
// status face, the post-session lines on both pairing
// pages — must use the tabled wording for that state.
// Perspective differences are allowed only where the
// v0.6.209 INTERACTION.md card rules them deliberate
// (the list-hidden privacy asymmetry, the banner's
// never-softening warning, the floating bar's space
// shorthand on the native side, which is outside this
// lib/ census as in pass #1). History surfaces state
// no session state at all, by design.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n');

int _count(String needle) => needle.allMatches(_lib()).length;

void main() {
  test('peer-gone has one sentence on the controller side', () {
    // connectFailureText (connect wait) + the in-session
    // status face: same role, same event, one wording.
    // The shorter drifted variant must not exist.
    expect(_count('对方已断开连接。'), 2);
    expect(_count('对方已断开。'), 0);
  });

  test('owner pause is named identically on owner surfaces', () {
    // Stop-menu title + host status card + the one inside
    // the controller's perspective-prefixed variant.
    expect(_count('已暂停协助'), 3);
    expect(_count('对方已暂停协助'), 1);
  });

  test('sensitive pause is the one character-identical twin', () {
    // Host status card + controller face + the doc quote
    // in sensitive_apps.dart that asserts both sides.
    expect(_count('敏感应用已暂停共享'), 3);
  });

  test('list-hidden wording keeps its privacy asymmetry', () {
    // Owner surface names the mechanism; the controller
    // face must stay neutral and never name the list.
    expect(_count('名单应用已暂停共享'), 1);
    expect(_count('当前应用已被对方设为不可见'), 1);
  });

  test('capture-revoked twins both name the system as actor', () {
    expect(_count('共享已被系统停止，点按钮重新开始。'), 1);
    expect(_count('对方的屏幕共享被系统暂停，等对方重新开始。'), 1);
  });

  test('stop-menu freeze wording lives only in the menu', () {
    expect(_count('协助已冻结'), 1);
    expect(_count('对方暂时点不了。'), 1);
  });

  test('drop family keeps its event boundaries', () {
    // Heartbeat-lost (host, an interruption) vs the
    // controller's reconnecting line vs a withdrawn
    // request (a cancellation, a different event).
    expect(_count('对方连接中断，会话已结束。'), 1);
    expect(_count('连接中断，正在重连'), 2);
    expect(_count('对方已取消连接。'), 1);
    expect(_count('画面几秒没更新'), 1);
  });

  test('history states no session state at all', () {
    final history = File('lib/history.dart').readAsStringSync();
    expect('暂停'.allMatches(history).length, 0);
    expect('断开'.allMatches(history).length, 0);
    expect('中断'.allMatches(history).length, 0);
  });
}
