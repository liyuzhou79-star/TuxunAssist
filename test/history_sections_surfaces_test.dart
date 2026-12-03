// v0.6.307 third-order cross-surface pass #100: the two history
// sections as a mirrored pair — host ('别人协助你') and controller
// ('你协助别人') carry the same pieces once each; the summary format
// has one definition and three calls, the share text one definition
// and two calls; only the clear-confirm content forks by direction.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _hostRegion() {
  final src = File('lib/session_pages.dart').readAsStringSync();
  final start = src.indexOf("Text('协助记录',");
  final end = src.indexOf('List<SessionRecord> _guestHistory', start);
  return src.substring(start, end);
}

String _guestRegion() {
  final src = File('lib/session_pages.dart').readAsStringSync();
  final first = src.indexOf("Text('协助记录',");
  final start = src.indexOf("Text('协助记录',", first + 1);
  return src.substring(start, start + 4000);
}

int _count(String region, String needle) =>
    needle.allMatches(region).length;

void main() {
  test('host section: every piece once', () {
    final reg = _hostRegion();
    expect(_count(reg, "'协助记录'"), 1);
    expect(_count(reg, "'还没有协助记录。'"), 1);
    expect(_count(reg, 'historySummary(_hostHistory)'), 1);
    expect(_count(reg, 'Dismissible('), 1);
    expect(_count(reg, "'删除这条协助记录？'"), 1);
    expect(_count(reg, 'onPressed: _shareHistory,'), 1);
    expect(_count(reg, 'onPressed: _clearHistory,'), 1);
  });

  test('guest section: the same pieces once', () {
    final reg = _guestRegion();
    expect(_count(reg, "'协助记录'"), 1);
    expect(_count(reg, "'还没有协助记录。'"), 1);
    expect(_count(reg, 'historySummary(_guestHistory)'), 1);
    expect(_count(reg, 'Dismissible('), 1);
    expect(_count(reg, "'删除这条协助记录？'"), 1);
    expect(_count(reg, 'onPressed: _shareGuestHistory,'), 1);
    expect(_count(reg, 'onPressed: _clearGuestHistory,'), 1);
  });

  test('shared formats: summary one def three calls, share one def two',
      () {
    final hist = File('lib/history.dart').readAsStringSync();
    expect(_count(hist, 'String historySummary('), 1);
    expect(_count(hist, 'historySummary('), 2);
    expect(_count(hist, 'String historyShareText('), 1);
    final pages = File('lib/session_pages.dart').readAsStringSync();
    expect(_count(pages, 'historyShareText('), 2);
    expect(_count(pages, "tooltip: '分享记录'"), 2);
  });

  test('clear confirm forks by direction, delete confirm does not', () {
    final pages = File('lib/session_pages.dart').readAsStringSync();
    expect(_count(pages, "'清除协助记录？'"), 2);
    expect(_count(pages, "'只清除这台手机上「别人协助你」的记录。'"), 1);
    expect(_count(pages, "'只清除这台手机上「你协助别人」的记录。'"), 1);
    expect(_count(pages, "'只删这台手机上的这条记录。'"), 2);
    expect(_count(pages, 'Future<void> _shareHistory('), 1);
    expect(_count(pages, 'Future<void> _clearHistory('), 1);
    expect(_count(pages, 'Future<void> _shareGuestHistory('), 1);
    expect(_count(pages, 'Future<void> _clearGuestHistory('), 1);
  });
}
