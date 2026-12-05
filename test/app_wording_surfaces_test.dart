// v0.6.402 third-order cross-surface pass #189: the bare '应用'
// wording — 26 occurrences in six groups: the hidden-list app
// family x8, sensitive apps x4, the assist-time invisible apps x2,
// open-app x2, and ten one-offs. The 26 were only ever
// piecemeal-pinned by earlier passes (hidden_apps_page,
// sensitive_list, app_lock); no total census existed before. This
// pass pins only the total and the six-way split. Note: hidden 145
// and settings 525 each carry two 应用 on one line — count
// occurrences, not lines.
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
  test('total: 26 应用 across the library', () {
    expect(_count(_lib(), '应用'), 26);
  });

  test('split: hidden-list family x8, sensitive x4, invisible x2, open x2', () {
    final src = _lib();
    expect(_count(src, '名单应用'), 5);
    expect(_count(src, '名单里的应用'), 2);
    expect(_count(src, '名单内的应用'), 1);
    expect(_count(src, '敏感应用'), 4);
    expect(_count(src, '协助时不可见的应用'), 2);
    expect(_count(src, '打开应用'), 2);
  });

  test('repeated sentence: sensitive paused-sharing x3', () {
    final src = _lib();
    expect(_count(src, '敏感应用已暂停共享'), 3);
  });

  test('the ten one-offs, each x1', () {
    final src = _lib();
    expect(_count(src, '应用数据'), 1);
    expect(_count(src, '应用锁'), 1);
    expect(_count(src, '全部应用'), 1);
    expect(_count(src, '应用列表'), 1);
    expect(_count(src, '可启动的应用'), 1);
    expect(_count(src, '支付、银行类应用'), 1);
    expect(_count(src, '应用文件夹'), 1);
    expect(_count(src, '未知应用'), 1);
    expect(_count(src, '对方打开了不可见的应用'), 1);
    expect(_count(src, '当前应用'), 1);
  });
}
