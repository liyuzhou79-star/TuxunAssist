// v0.6.393 third-order cross-surface pass #180: the bare '锁'
// wording — 10 occurrences in four groups: 应用锁 x1, 解锁
// x4, 锁定 x4, 锁屏 x1. Every one of the 10 — including the
// total itself — was already pinned line by line by earlier
// passes (#132 locked_wording pinned the total, the four
// groups, and the lock-screen distinction; toggle_set,
// settings_page_surfaces, app_lock_faces, fraud_warning,
// peer_wording, and payment_wording pinned the individual
// lines). This pass pins only the total and the four-way
// split as a cross-check.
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
  test('total: 10 锁 across the library', () {
    expect(_count(_lib(), '锁'), 10);
  });

  test('split: 应用锁 x1, 解锁 x4, 锁定 x4, 锁屏 x1', () {
    final src = _lib();
    expect(_count(src, '应用锁'), 1);
    expect(_count(src, '解锁'), 4);
    expect(_count(src, '锁定'), 4);
    expect(_count(src, '锁屏'), 1);
  });

  test('锁定 splits: pairing lock x3, gate face x1', () {
    final src = _lib();
    expect(_count(src, '对方配对码已锁定，请对方重新生成。'), 1);
    expect(_count(src, '错误次数太多，这个配对码已锁定，请重新生成。'), 1);
    expect(
      _count(src, '• 配对码 5 分钟过期、只能用一次、输错 5 次锁定。'),
      1,
    );
    expect(_count(src, 'TuxunAssist 已锁定'), 1);
  });
}
