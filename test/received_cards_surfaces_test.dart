// v0.6.273 third-order cross-surface pass #66: the received
// cards — one text card (one definition, two call sites) and one
// file card (one definition, used once inside receivedFileSlot,
// which is itself called once per session page), both sharing
// the same container colour and the same '关闭' tooltip word.
// The 500-grapheme cap is pass #19, the file landing order is
// pass #29 — neither re-pinned here.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n');

int _count(String needle) => needle.allMatches(_lib()).length;

void main() {
  test('text card: one definition, two calls, one height function', () {
    expect(_count('_ReceivedTextCard('), 3);
    expect(_count('const _ReceivedTextCard('), 1);
    expect(_count('对方发来文字'), 1);
    expect(_count('receivedTextMaxHeight('), 2);
  });

  test('file card: one definition, one slot, two calls', () {
    expect(_count('_ReceivedFileCard('), 2);
    expect(_count('receivedFileSlot('), 3);
    expect(_count('Widget receivedFileSlot('), 1);
    expect(_count('receivedFileDisplaySize('), 2);
    expect(_count('已保存到应用文件夹'), 1);
    expect(_count('分享文件'), 1);
  });

  test('both cards share the close word', () {
    expect(_count("tooltip: '关闭'"), 2);
    // The text card's copy snackbar is the plain '已复制。'; the
    // other copy snackbars name what was copied ('配对码已复制。'
    // ×3, '诊断信息已复制。' ×1), so the full SnackBar form is
    // the unique needle for this card.
    expect(_count("const SnackBar(content: Text('已复制。'))"), 1);
  });
}
