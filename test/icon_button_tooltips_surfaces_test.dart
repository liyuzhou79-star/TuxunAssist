// v0.6.320 third-order cross-surface pass #107: the icon-button
// tooltip wording — 9 IconButtons, 9 tooltips, one-to-one. No
// icon-only button lacks a tooltip. Two pairs are deliberate:
// '关闭' ×2 (received-text card + received-file card, both "close
// this card") and '分享记录' ×2 (host + guest history headers, the
// #100 twin pair). The controller top bar's three (#87) each carry
// the tooltip matching its action. The 29 icon+text buttons carry
// visible text labels and need no tooltip; the three other tap
// targets are not icon buttons at all (QR InkWell with a Semantics
// label, the remote screen tap surface, the text-labelled hero
// card).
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
  test('one-to-one: 9 IconButtons, 9 tooltips', () {
    final src = _lib();
    expect(_count(src, 'IconButton('), 9);
    expect(_count(src, 'tooltip:'), 9);
  });

  test('close pair: one on each received card', () {
    final pages = File('lib/session_pages.dart').readAsStringSync();
    expect(_count(_lib(), "tooltip: '关闭'"), 2);
    expect(_count(pages, "tooltip: '关闭'"), 2);
  });

  test('share-history pair: one on each history header', () {
    final pages = File('lib/session_pages.dart').readAsStringSync();
    expect(_count(_lib(), "tooltip: '分享记录'"), 2);
    expect(_count(pages, "tooltip: '分享记录'"), 2);
  });

  test('every other tooltip appears exactly once', () {
    final src = _lib();
    expect(_count(src, "tooltip: '分享文件'"), 1);
    expect(_count(src, "tooltip: '发文件'"), 1);
    expect(_count(src, "tooltip: '发文字'"), 1);
    expect(_count(src, "tooltip: '断开'"), 1);
    expect(_count(src, "tooltip: '刷新状态'"), 1);
  });

  test('icon+text buttons carry visible labels; QR tap target is labelled',
      () {
    final src = _lib();
    expect(
        _count(src, '.icon('),
        29);
    expect(_count(src, "label: '放大配对二维码'"), 1);
  });
}
