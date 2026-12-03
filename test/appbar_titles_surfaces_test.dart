// v0.6.311 third-order cross-surface pass #104: the AppBar titles —
// 12 AppBar( constructions, one per page, each with a title. Six
// entry-row/title pairs (two hero cards + four entry-card rows) use
// the same words on both sides. Two exceptions, one each: the home
// page title is a brand row (icon + 'TuxunAssist'), and the
// controller session page title is dynamic ('正在协助：<host name>').
// No SliverAppBar anywhere.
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
  test('twelve AppBars, five in main, five in session pages, one each elsewhere',
      () {
    final src = _lib();
    expect(_count(src, 'AppBar('), 12);
    expect(_count(File('lib/main.dart').readAsStringSync(), 'AppBar('),
        5);
    expect(
        _count(File('lib/session_pages.dart').readAsStringSync(),
            'AppBar('),
        5);
    expect(_count(File('lib/settings_page.dart').readAsStringSync(),
        'AppBar('), 1);
    expect(_count(File('lib/hidden_apps_page.dart').readAsStringSync(),
        'AppBar('), 1);
    expect(_count(src, 'SliverAppBar'), 0);
  });

  test('every page title appears once, except the entry-row titles',
      () {
    final src = _lib();
    // Titles with no entry row: once, as the AppBar title.
    for (final title in [
      "'安全提醒'",
      "'扫描配对二维码'",
      "'正在协助中'",
    ]) {
      expect(_count(src, title), 1, reason: title);
    }
    // The two hero titles: three times each — hero card, session-page
    // AppBar, and the history summary direction word (history.dart).
    for (final title in [
      "'请求协助'",
      "'协助别人'",
    ]) {
      expect(_count(src, title), 3, reason: title);
    }
    // Titles that also name an entry row: twice (row + AppBar).
    for (final title in [
      "'权限检查'",
      "'本机配对演示'",
      "'关于'",
      "'设置'",
      "'协助时不可见的应用'",
    ]) {
      expect(_count(src, title), 2, reason: title);
    }
  });

  test('entry rows pair with destination titles', () {
    final main = File('lib/main.dart').readAsStringSync();
    for (final row in [
      "'权限检查'",
      "'本机配对演示'",
      "'关于'",
    ]) {
      // Once as the home entry-row label, once as the destination
      // AppBar title in the same file.
      expect(_count(main, row), 2, reason: row);
    }
    // '设置' is split: entry row in main, AppBar title in settings.
    expect(_count(main, "'设置'"), 1);
    expect(
        _count(File('lib/settings_page.dart').readAsStringSync(),
            "'设置'"),
        1);
    final pages = File('lib/session_pages.dart').readAsStringSync();
    expect(_count(pages, "'请求协助'"), 1);
    expect(_count(pages, "'协助别人'"), 1);
    // The hidden-apps page is reached from a settings row, same words.
    final settings = File('lib/settings_page.dart').readAsStringSync();
    expect(_count(settings, "'协助时不可见的应用'"), 1);
    expect(_count(File('lib/hidden_apps_page.dart').readAsStringSync(),
        "'协助时不可见的应用'"), 1);
  });

  test('two exceptions, one each: brand row home, dynamic controller title',
      () {
    final src = _lib();
    expect(_count(src, "const Text('TuxunAssist')"), 1);
    expect(_count(src, "'正在协助：\${widget.hostName}'"), 1);
    expect(_count(src, 'TextOverflow.ellipsis'), 1);
  });
}
