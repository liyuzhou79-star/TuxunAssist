// v0.6.290 third-order cross-surface pass #83: the join page is
// four cards — nearby devices (with the recents section inside
// it, shown only when non-empty), self-check, input (address +
// code + connect + scan), guest history. The queue's "five cards"
// was wrong: recents is a conditional section, not a card.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _join() {
  final src = File('lib/session_pages.dart').readAsStringSync();
  // The build method only: the state class also holds the two clear
  // dialogs, whose '清除' buttons would double-count the card ones.
  final state = src.indexOf('class _JoinPageState');
  final start =
      src.indexOf('Widget build(BuildContext context) {', state);
  final end = src.indexOf('class ScannerPage');
  return src.substring(start, end);
}

int _count(String needle) => needle.allMatches(_join()).length;

void main() {
  test('four cards, five section titles', () {
    expect(_count('Card('), 4);
    expect(_count('附近的设备'), 1);
    expect(_count('最近连接'), 1);
    expect(_count('本机自检'), 1);
    expect(_count('输入连接信息'), 1);
    expect(_count("Text('协助记录',"), 1);
  });

  test('discovery card: one rescan, one empty text, three lists', () {
    expect(_count('重新搜索'), 1);
    expect(_count('discoveryEmptyText('), 1);
    // Discovery row + recents row + history row, one tile each.
    expect(_count('ListTile('), 3);
  });

  test('recents is a conditional section inside the discovery card', () {
    expect(_count('if (_recents.isNotEmpty)'), 1);
    expect(_count('点选填地址，长按改名，左滑删除；每次仍要新配对码。'), 1);
  });

  test('input card: two fields, connect + scan; history card: share + clear', () {
    expect(_count('TextField('), 2);
    expect(_count("labelText: '对方地址（如 192.168.1.23）'"), 1);
    expect(_count("labelText: '6 位配对码'"), 1);
    expect(_count('只输了尾号，将连接'), 1);
    expect(_count("child: const Text('连接')"), 1);
    expect(_count("label: const Text('扫码')"), 1);
    // One clear on the recents section, one on the history card.
    expect(_count("child: const Text('清除')"), 2);
    expect(_count('还没有协助记录。'), 1);
    expect(_count('historySummary('), 1);
  });
}
