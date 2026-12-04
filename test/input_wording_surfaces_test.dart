// v0.6.355 third-order cross-surface pass #142: the '输入'
// wording — 12 occurrences. Input means only one thing:
// a person typing something into a field. Three join-page
// '输入配对码即可。' lines share one sentence shape; the two
// section titles (demo page, join page) share the keyboard
// icon + titleMedium style; the scanner way back is the same
// phrase in a sentence and on a button.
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
  test('total: 12 输入 across the library', () {
    expect(_count(_lib(), '输入'), 12);
  });

  test('join page: three input-the-code lines, same shape', () {
    final src = _lib();
    expect(_count(src, '已选设备，输入配对码即可。'), 2);
    expect(_count(src, '已填入地址，输入配对码即可。'), 1);
  });

  test('scanner way back: same phrase in a sentence and on a button', () {
    expect(_count(_lib(), '返回手动输入'), 2);
  });

  test('PIN face, text hint, section titles, demo hint, ended line', () {
    final src = _lib();
    expect(_count(src, '两次输入不一致。'), 1);
    expect(_count(src, '输入 PIN'), 1);
    expect(_count(src, '输入要发的文字'), 1);
    expect(_count(src, '输入连接信息'), 1);
    expect(_count(src, '输入对方的配对码'), 1);
    expect(_count(src, '本机演示：输入上面的码试一次。'), 1);
    expect(_count(src, '再次协助时，请输入对方的新配对码。'), 1);
  });
}
