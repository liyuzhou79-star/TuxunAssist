// v0.6.191 text-align set pass: textAlign exists only as
// TextAlign.center, in three roles — the pairing-code entry
// twins (digits centred for digit-by-digit checking), the
// big-code dialog's display digits, and the two 44dp
// placeholder faces (scanner error face; controller
// waiting-for-first-frame face). The waiting face is the
// scanner face's composition twin (v0.6.184: Center >
// Padding(24) > Column(min) > Icon(44) + 12 gap + Text) but
// was missing the centre alignment, so its long line wrapped
// start-aligned under a centred icon; this pass aligned it.
// Every other Text carries no textAlign at all (default
// start); no right/end/justify exists anywhere. This ledger
// pins the census so a one-off alignment fails here first.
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
  test('alignment exists only as the centred five', () {
    expect(_count('textAlign:'), 5);
    expect(_count('TextAlign.center'), 5);
  });

  test('no other alignment value exists anywhere', () {
    expect(_count('TextAlign.start'), 0);
    expect(_count('TextAlign.end'), 0);
    expect(_count('TextAlign.right'), 0);
    expect(_count('TextAlign.left'), 0);
    expect(_count('TextAlign.justify'), 0);
  });
}
