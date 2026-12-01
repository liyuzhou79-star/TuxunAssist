// v0.6.188 letter-spacing set pass: hand-written tracking exists
// only on pairing-code digits, in two role steps — the two code
// entry fields share one identical 20sp/6 literal (twins since
// v0.6.20: digit-by-digit checking while typing), and the
// big-code dialog's display digits take 4 on top of their
// space-joined spelling. All other text rides the type scale's
// own tracking. This ledger pins the census so a one-off
// letterSpacing fails here first.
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
  test('letter spacing exists only in the two tabled steps', () {
    expect(_count('letterSpacing'), 3);
    expect(_count('letterSpacing: 6'), 2);
    expect(_count('letterSpacing: 4'), 1);
  });

  test('the two entry fields stay one identical literal', () {
    expect(_count('fontSize: 20, letterSpacing: 6'), 2);
  });

  test('no word spacing override exists anywhere', () {
    expect(_count('wordSpacing'), 0);
  });
}
