// v0.6.279 third-order cross-surface pass #72: the
// two enlarged-code doors (big-code dialog, big-QR
// dialog) share one expiry predicate and one
// expired sentence; the countdown ring is used by
// exactly one countdown widget. The expired
// sentence is five hand-written copies of one
// wording, not a shared constant — the count is
// pinned so a future wording change touches all
// five.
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
  test('big-code dialog, one definition two calls', () {
    expect(_count('showBigCodeDialog('), 3);
    expect(_count('Future<void> showBigCodeDialog('), 1);
  });

  test('big-QR dialog, one entry point', () {
    expect(_count('_BigQrDialog'), 7);
    expect(_count('_showBigQr'), 2);
  });

  test('one expiry predicate, two getters', () {
    expect(_count('bigCodeExpired('), 3);
    expect(_count('bool bigCodeExpired('), 1);
    expect(_count("'配对码已失效，请重新生成。'"), 5);
  });

  test('countdown ring, one consumer', () {
    expect(_count('PairingCountdown('), 3);
    expect(_count('CountdownRing('), 2);
  });
}
