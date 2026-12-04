// v0.6.349 third-order cross-surface pass #137: the '提醒'
// wording — 4 occurrences. Remind means only two things:
// the Shizuku startup reminder (settings side) and the
// anti-fraud safety reminder (fraud page side). The two
// never swap jobs: '提醒连接 Shizuku' only ever appears on
// the settings side (diagnostics line + settings row),
// '安全提醒' only ever on the fraud page (page title +
// checkbox). '上面的提醒' appears exactly once — it points
// at the fraud rules written above it on the same page.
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
  test('total: 4 提醒 across the library', () {
    expect(_count(_lib(), '提醒'), 4);
  });

  test('Shizuku startup reminder: diagnostics line and settings row', () {
    final src = _lib();
    expect(_count(src, '启动时提醒连接 Shizuku'), 2);
    expect(_count(src, '启动时提醒连接 Shizuku：'), 1);
    expect(_count(src, "title: const Text('启动时提醒连接 Shizuku')"), 1);
  });

  test('fraud page: title once, checkbox once', () {
    final src = _lib();
    expect(_count(src, '安全提醒'), 1);
    expect(_count(src, "title: const Text('安全提醒')"), 1);
    expect(_count(src, '我已看懂上面的提醒，只和可信的人使用'), 1);
    expect(_count(src, '上面的提醒'), 1);
  });
}
