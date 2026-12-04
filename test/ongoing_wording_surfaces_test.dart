// v0.6.362 third-order cross-surface pass #149: the '正在'
// wording — 20 occurrences, one meaning: something is in
// progress right now. Ten carry '…' (all waiting on the peer
// or the system); the other ten name a state or quote a phrase.
// Most occurrences were already pinned by reconnect,
// connect_failure, search, broadcast, retry, address, #130,
// #144, fraud page, and shizuku; this pass pins the total and
// the group counts only.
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

  test('reconnect two, retry four', () {
    final src = _lib();
    expect(_count(src, '正在重连'), 2);
    expect(_count(src, '正在重试'), 4);
  });

  test('search and broadcast six', () {
    final src = _lib();
    expect(_count(src, '正在搜索'), 2);
    expect(_count(src, '正在开启广播…'), 1);
    expect(_count(src, '正在自动重试'), 1);
    expect(_count(src, '正在搜索 · 已发现'), 1);
    expect(_count(src, '正在搜索附近设备'), 1);
  });

  test('the remaining ten one-offs', () {
    final src = _lib();
    expect(_count(src, '正在准备…'), 1);
    expect(_count(src, '正在连接，等待对方点“同意”…'), 1);
    expect(_count(src, '正在打开相机…'), 1);
    expect(_count(src, '正在协助中'), 1);
    expect(_count(src, '正在查看您的屏幕'), 1);
    expect(_count(src, '正在协助：'), 1);
    expect(_count(src, '正在读取应用列表…'), 1);
    expect(_count(src, '检测到 Shizuku 正在运行'), 1);
    expect(_count(src, '正在共享'), 1);
    expect(_count(src, '正在检查权限…'), 1);
  });
}
