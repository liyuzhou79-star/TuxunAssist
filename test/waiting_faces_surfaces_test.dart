// v0.6.309 third-order cross-surface pass #102: the '正在…' waiting
// faces — 20 occurrences in five groups: discovery/broadcast (8, all
// inside the three pure NSD text functions), connect/wait (3), live
// session (3), four one-off sentences, and two raw status-card
// readouts (the deliberate #54 second track). Every sentence appears
// in exactly one place.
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
  test('total: 20 正在 across the library', () {
    expect(_count(_lib(), '正在'), 20);
  });

  test('discovery and broadcast: 8, all in the pure text functions', () {
    final lan = File('lib/lan_session.dart').readAsStringSync();
    expect(_count(lan, '正在'), 8);
    expect(_count(lan, '正在重连'), 2);
    expect(_count(lan, '正在搜索'), 2);
    expect(_count(lan, '正在开启广播'), 1);
    expect(_count(lan, '正在重试'), 2);
  });

  test('connect and wait: three sentences, once each', () {
    final pages = File('lib/session_pages.dart').readAsStringSync();
    expect(_count(pages, "'正在准备…'"), 1);
    expect(_count(pages, "'正在连接，等待对方点“同意”…'"), 1);
    expect(_count(pages, "'正在打开相机…'"), 1);
  });

  test('live session trio, one-offs, and the status-card second track',
      () {
    final src = _lib();
    expect(_count(src, "'正在协助中'"), 1);
    expect(_count(src, '正在查看您的屏幕'), 1);
    expect(_count(src, "'正在协助："), 1);
    expect(_count(src, "'正在读取应用列表…'"), 1);
    expect(_count(src, "'正在检查权限…'"), 1);
    expect(_count(src, "'检测到 Shizuku 正在运行'"), 1);
    expect(_count(src, '正在共享'), 1);
    expect(_count(src, '失败，正在重试'), 2);
  });
}
