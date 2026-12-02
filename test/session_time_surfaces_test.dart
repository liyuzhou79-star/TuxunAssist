// v0.6.248 third-order cross-surface pass #41: a
// stored unix-seconds timestamp has ONE text
// shape. formatSessionTime is defined once and
// called at five points (two history line
// builders, two history renders, and the recent
// device's last-connected line — two different
// timestamps deliberately sharing one shape). The
// seconds→milliseconds conversion happens only
// inside the formatter; every other
// fromMillisecondsSinceEpoch in lib is a liveness
// sentinel's epoch-0 reset, unrelated to
// presentation. The stored value stays raw
// seconds (#40's rule for fps applies here too).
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
  test('one time formatter, five presentation calls', () {
    expect(_count('formatSessionTime('), 6);
    expect(_count('String formatSessionTime(int unixSeconds)'), 1);
  });

  test('the epoch conversion happens inside the formatter only', () {
    expect(_count('fromMillisecondsSinceEpoch(unixSeconds * 1000)'), 1);
  });

  test('remaining epoch calls are sentinel resets', () {
    expect(_count('fromMillisecondsSinceEpoch(0)'), 4);
  });

  test('no other epoch conversion exists', () {
    // The formatter's one + the four sentinel resets
    // account for every epoch call in lib.
    expect(_count('fromMillisecondsSinceEpoch'), 5);
  });
}
