// v0.6.219 third-order cross-surface pass #12: a file's
// size is formatted by ONE helper (formatBytes) at its
// only two display faces — the incoming-offer confirm
// dialog (the sender-DECLARED size, the only number
// available before accepting) and the received-file
// card (the MEASURED size via receivedFileDisplaySize,
// computed from the payload that actually arrived).
// The 4 MB cap is one constant enforced on both the
// send and receive paths, stated to the user in one
// sentence.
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
  test('one formatter, two display faces', () {
    expect(_count('String formatBytes(int bytes)'), 1);
    // Definition + offer dialog + received card.
    expect(_count('formatBytes('), 3);
  });

  test('the received card measures, never parrots the offer', () {
    // Definition + the one call that feeds the card.
    expect(_count('receivedFileDisplaySize('), 2);
  });

  test('one cap constant, enforced on both paths', () {
    expect(_count('const int kMaxFileBytes = 4 * 1024 * 1024;'), 1);
    // Send-side pick check + receive-side offer check.
    expect(_count('> kMaxFileBytes'), 2);
    expect(_count('文件超过 4 MB，发不了。'), 1);
  });

  test('no hand-rolled size math outside the formatter', () {
    // The KB/MB divisions live only inside formatBytes;
    // a second site dividing bytes by 1024 would be a
    // second formatter.
    expect(_count('/ 1024).toStringAsFixed'), 1);
    expect(_count('/ (1024 * 1024)).toStringAsFixed'), 1);
  });
}
