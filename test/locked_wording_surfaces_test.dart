// v0.6.344 third-order cross-surface pass #132: the '锁定'
// wording — 4 occurrences. Locked means only two locks: the
// pairing code locked after five wrong tries, and the app
// lock gate. One word, two subjects: 配对码已锁定 vs
// TuxunAssist 已锁定. The ways out differ: the app lock can
// be unlocked (two buttons on the gate), the pairing lock
// cannot — only regenerate. 锁屏 is a third, unrelated use:
// the lock screen as a sensitive surface, not a lock state.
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
  test('total: 4 锁定 across the library', () {
    expect(_count(_lib(), '锁定'), 4);
  });

  test('pairing lock: guest line and host line, once each', () {
    final src = _lib();
    expect(_count(src, '对方配对码已锁定，请对方重新生成。'), 1);
    expect(_count(src, '错误次数太多，这个配对码已锁定，请重新生成。'), 1);
    expect(
      _count(src, '• 配对码 5 分钟过期、只能用一次、输错 5 次锁定。'),
      1,
    );
  });

  test('app lock gate: one locked face, four ways back', () {
    final src = _lib();
    expect(_count(src, 'TuxunAssist 已锁定'), 1);
    expect(_count(src, '解锁'), 4);
    expect(_count(src, "const Text('用指纹解锁')"), 1);
    expect(_count(src, "const Text('解锁')"), 1);
    expect(_count(src, '打开应用要先用指纹或 PIN 解锁。'), 1);
    expect(_count(src, '打开应用要先用 PIN 解锁。'), 1);
  });

  test('bare 锁: 10 total, one 应用锁, one 锁屏', () {
    final src = _lib();
    expect(_count(src, '锁'), 10);
    expect(_count(src, '应用锁'), 1);
    expect(_count(src, '锁屏'), 1);
  });
}
