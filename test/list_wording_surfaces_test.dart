// v0.6.406 third-order cross-surface pass #193: the bare '名单'
// wording — 12 occurrences in five groups: 名单应用 x5, 名单里的/
// 内的应用 x3, 黑名单/白名单 x2, 电池白名单 x1, 在你的名单里 x1.
// The 12 were only ever piecemeal-pinned by earlier passes
// (hidden_apps_page and friends); no total census existed before.
// This pass pins only the total and the five-way split. Note:
// '白名单' is x2 overall (plain label + 电池白名单), so the split
// pins the plain label by its full widget text and 电池白名单
// separately; hidden 145 carries two 名单 on one line — count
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
  test('total: 12 名单 across the library', () {
    expect(_count(_lib(), '名单'), 12);
  });

  test('split: list apps x5, in-list apps x3, black/white x2, battery x1, your list x1', () {
    final src = _lib();
    expect(_count(src, '名单应用'), 5);
    expect(_count(src, '名单里的应用'), 2);
    expect(_count(src, '名单内的应用'), 1);
    expect(_count(src, '黑名单'), 1);
    expect(_count(src, "label: Text('白名单')"), 1);
    expect(_count(src, '电池白名单'), 1);
    expect(_count(src, '在你的名单里'), 1);
  });

  test('the hidden-page mode sentences, each x1', () {
    final src = _lib();
    expect(_count(src, '只有名单里的应用可见。'), 1);
    expect(_count(src, '名单里的应用不可见。'), 1);
    expect(_count(src, '名单应用打开时自动回到桌面'), 1);
    expect(_count(src, '打开名单应用时，本机自动按一次主页键。'), 1);
  });

  test('the alert sentences, each x1', () {
    final src = _lib();
    expect(_count(src, '在你的名单里，画面已暂停，对方看不到。'), 1);
    expect(_count(src, '名单内的应用不出现在共享画面里。'), 1);
    expect(_count(src, '名单应用被打开'), 1);
    expect(_count(src, '名单应用打开过'), 1);
  });
}
