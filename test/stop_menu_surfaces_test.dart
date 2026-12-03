// v0.6.291 third-order cross-surface pass #84: the owner stop
// menu — one definition, three call sites (floating bar + two
// page buttons), one title pair, one content line, four button
// slots with four return values. The freeze itself is pass
// #63's menu_freeze ledger; this pass pins the dialog's labels.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _menu() {
  final src = File('lib/session_pages.dart').readAsStringSync();
  final start = src.indexOf('Future<void> _openStopMenu()');
  final end = src.indexOf('Future<void> _end(');
  return src.substring(start, end);
}

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n');

int _count(String needle) => needle.allMatches(_menu()).length;
int _countLib(String needle) => needle.allMatches(_lib()).length;

void main() {
  test('one definition, three call sites', () {
    expect(_count('Future<void> _openStopMenu() async'), 1);
    // One direct call (floating bar) + two tear-off references
    // (the page's two '断开连接' buttons).
    expect(_countLib('_openStopMenu'), 4);
    expect(_countLib('_openStopMenu('), 2);
  });

  test('one title pair, one content line', () {
    expect(_count("Text(paused ? '已暂停协助' : '协助已冻结')"), 1);
    expect(_count('对方暂时点不了。'), 1);
  });

  test('four button slots, four return values', () {
    expect(_count('TextButton('), 4);
    expect(_count("child: const Text('暂停协助')"), 1);
    expect(_count("child: const Text('恢复协助')"), 1);
    expect(_count("child: const Text('结束协助')"), 1);
    expect(_count("Text(paused ? '关闭' : '继续协助')"), 1);
    expect(_count("pop('pause')"), 1);
    expect(_count("pop('resume')"), 1);
    expect(_count("pop('end')"), 1);
    expect(_count("pop('close')"), 1);
  });

  test('freeze precedes the menu', () {
    expect(_count('setState(() => _menuFrozen = true)'), 1);
  });
}
