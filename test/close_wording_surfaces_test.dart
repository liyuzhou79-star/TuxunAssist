// v0.6.375 third-order cross-surface pass #162: the '关闭'
// wording — 6 occurrences, one meaning: closing the current
// card / layer. One was unpinned and is newly pinned by this
// pass: the big-code dialog comment (session_pages:734,
// '关闭 stays live' — the expired face dims the QR but never
// closes itself). The rest were already pinned by
// icon_button_tooltips, received_cards, stop_menu, and
// dialog_buttons tests (cross-checked, not re-pinned here
// except as census counts). Counts are occurrences; all six
// sit on separate lines.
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
  test('total: 6 关闭 across the library', () {
    expect(_count(_lib(), '关闭'), 6);
  });

  test('buttons: two plain, one against 继续协助', () {
    final src = _lib();
    expect(_count(src, "const Text('关闭')"), 2);
    expect(_count(src, "Text(paused ? '关闭' : '继续协助')"), 1);
  });

  test('tooltips and the newly pinned comment', () {
    final src = _lib();
    expect(_count(src, "tooltip: '关闭'"), 2);
    expect(_count(src, '关闭 stays live'), 1);
  });
}
