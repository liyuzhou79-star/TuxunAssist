// v0.6.413 third-order cross-surface pass #200: the bare '中断'
// wording — 4 occurrences in two groups: 连接中断 x3, 被中断 x1.
// '中断' is not '断开': disconnect_wording pins '断开' (a deliberate
// hang-up), while '中断' is the line itself breaking — reconnecting,
// or the peer side already over. No total census for bare '中断'
// existed before. This pass pins only the total and the two-way
// split. Note: lan 153 also carries '还剩' (#202's word); each
// pass pins its own word.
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
  test('total: 4 中断 across the library', () {
    expect(_count(_lib(), '中断'), 4);
  });

  test('split: 连接中断 x3, 被中断 x1', () {
    final src = _lib();
    expect(_count(src, '连接中断'), 3);
    expect(_count(src, '被中断'), 1);
  });

  test('the three 连接中断 lines', () {
    final src = _lib();
    expect(_count(src, '连接中断，正在重连…'), 2);
    expect(_count(src, '对方连接中断，会话已结束。'), 1);
  });

  test('the 被中断 line and the file split', () {
    final src = _lib();
    expect(_count(src, '开了会话更不易被中断。'), 1);
    expect(_count(_file('lan_session.dart'), '中断'), 3);
    expect(_count(_file('main.dart'), '中断'), 1);
  });
}
