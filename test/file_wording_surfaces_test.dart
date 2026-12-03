// v0.6.336 third-order cross-surface pass #124: the '文件'
// wording — 14 occurrences. File sentences split into a send
// group and a receive group, each telling only its own story:
// the send group says whether my file went out, the receive
// group says whether their file arrived and landed. The three
// entries are named apart: '发文件' hands a file over, while
// '分享文件' opens the system share sheet. (The queue brief
// grouped 405 with receive; it sits in sendFile(), so it
// belongs to the send group — total unchanged.)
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
  test('total: 14 文件 across the library', () {
    expect(_count(_lib(), '文件'), 14);
  });

  test('send group: five sentences, one exit each', () {
    final src = _lib();
    for (final s in [
      '读不到这个文件。',
      '文件超过 4 MB，发不了。',
      '文件已发送。',
      '文件没发出去：对方没确认或拒绝了。',
      '文件没发出去：连接有问题。',
    ]) {
      expect(_count(src, s), 1, reason: s);
    }
    expect(_count(src, '文件没发出去：'), 2);
  });

  test('receive group: four sentences, one exit each', () {
    final src = _lib();
    for (final s in [
      '对方想发来文件',
      '对方的文件没发过来，这次接收已取消。',
      '收到的文件和对方确认的不一致，已拒绝。',
      '文件保存失败。',
    ]) {
      expect(_count(src, s), 1, reason: s);
    }
  });

  test('entries: two 发文件, one 分享文件', () {
    final src = _lib();
    expect(_count(src, "label: Text(fileBusy ? '等确认' : '发文件')"), 1);
    expect(_count(src, "tooltip: '发文件'"), 1);
    expect(_count(src, "tooltip: '分享文件'"), 1);
  });

  test('save note and leg-change comment: once each', () {
    final src = _lib();
    expect(_count(src, '已保存到应用文件夹'), 1);
    expect(_count(src, 'pinning 发文件 disabled until'), 1);
  });
}
