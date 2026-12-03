// v0.6.327 third-order cross-surface pass #114: the '开始'
// wording — 9 occurrences. Start means one thing only: the system
// screen capture starts. The same '开始共享屏幕' button lives on
// two host faces (idle + stopped-after-system-stop) with the same
// handler; '重新开始' appears only after a system stop. The
// diagnostics page's '开始投屏验证' is a self-check entry on the
// same start path.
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
  test('total: 9 开始 across the library', () {
    expect(_count(_lib(), '开始'), 9);
  });

  test('host start button: same label on both faces', () {
    expect(_count(_lib(), "const Text('开始共享屏幕')"), 2);
  });

  test('host prompts: idle and stopped faces differ', () {
    final src = _lib();
    for (final s in [
      '点按钮开始共享，系统会弹窗确认。',
      '共享已被系统停止，点按钮重新开始。',
    ]) {
      expect(_count(src, s), 1, reason: s);
    }
  });

  test('controller side: waiting and system-paused lines, once each', () {
    final src = _lib();
    for (final s in [
      '等对方开始共享，画面会出现在这里。',
      '对方的屏幕共享被系统暂停，等对方重新开始。',
    ]) {
      expect(_count(src, s), 1, reason: s);
    }
  });

  test('capture-check page: status holds two 开始, button once', () {
    final src = _lib();
    expect(_count(src, '未开始，开始时系统会弹窗确认。'), 1);
    expect(_count(src, "const Text('开始投屏验证')"), 1);
  });
}
