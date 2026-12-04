// v0.6.356 third-order cross-surface pass #143: the '朗读'
// wording — 6 occurrences. Read-aloud means only one thing:
// speaking the pairing code out so the other person can hear
// it. Three buttons (big-code dialog, host pairing card, demo
// pairing card) share one label, one icon and one function;
// the no-voice line lives in that one function.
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
  test('total: 6 朗读 across the library', () {
    expect(_count(_lib(), '朗读'), 6);
  });

  test('three read-aloud buttons share one label and one function', () {
    final src = _lib();
    expect(_count(src, "Text('朗读')"), 3);
    expect(_count(src, 'speakPairingCode(context,'), 3);
  });

  test('one no-voice line, shared by all three buttons', () {
    expect(_count(_lib(), '这台手机没有可用的语音朗读。'), 1);
  });

  test('shared comments with #141, counted once each', () {
    final src = _lib();
    expect(_count(src, '复制 / 朗读'), 1);
    expect(_count(src, '复制/分享/大字/朗读'), 1);
  });
}
