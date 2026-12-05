// v0.6.418 third-order cross-surface pass #205: the bare '运行'
// wording — 5 occurrences in four groups: 正在运行 x1, 未运行 x2,
// 运行中 x1, 在运行时 x1. 运行 means only running or not
// running — Shizuku running, the capture service running. No
// total census for bare '运行' existed before. This pass pins
// only the total and the four-way split. Note: settings 386
// holds two occurrences on one line (运行中 + 未运行) — count
// occurrences, not lines.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n');

String _file(String name) => File('lib/$name').readAsStringSync();

int _count(String region, String needle) =>
    needle.allMatches(region).length;

void main() {
  test('total: 5 运行 across the library', () {
    expect(_count(_lib(), '运行'), 5);
  });

  test('split: 正在运行 x1, 未运行 x2, 运行中 x1, 在运行时 x1', () {
    final src = _lib();
    expect(_count(src, '正在运行'), 1);
    expect(_count(src, '未运行'), 2);
    expect(_count(src, '运行中'), 1);
    expect(_count(src, '在运行时'), 1);
  });

  test('the Shizuku-running line and the capture-service line', () {
    final src = _lib();
    expect(_count(src, '检测到 Shizuku 正在运行'), 1);
    expect(_count(src, '抓屏服务：'), 1);
  });

  test('the file split', () {
    expect(_count(_file('main.dart'), '运行'), 1);
    expect(_count(_file('native_bridge.dart'), '运行'), 1);
    expect(_count(_file('settings_page.dart'), '运行'), 3);
  });
}
