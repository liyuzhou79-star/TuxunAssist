// v0.6.371 third-order cross-surface pass #158: the '文字'
// wording — 5 occurrences, all in session_pages.dart, one
// meaning: a text message passed between the two sides in
// a session. All five were already pinned by dialog_labels
// (the dialog title), input_hints/input_wording (the input
// hint), peer_wording/received_cards (the received card
// title), and text_send (the send button and tooltip) —
// this pass pins the total and the group counts only.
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
  test('total: 5 文字 across the library', () {
    expect(_count(_lib(), '文字'), 5);
  });

  test('send: 发文字 ×3 (109 + 4420 + 5040)', () {
    final src = _lib();
    expect(_count(src, '发文字'), 3);
    expect(_count(src, '发文字给对方'), 1);
  });

  test('input hint and received card: one each', () {
    final src = _lib();
    expect(_count(src, '输入要发的文字'), 1);
    expect(_count(src, '对方发来文字'), 1);
  });
}
