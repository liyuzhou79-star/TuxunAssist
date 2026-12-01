// v0.6.193 maxLength & counter set pass: across the six
// text fields (v0.6.192 census), a length cap exists only
// where a format, protocol or display bound exists. The
// pairing-code twins cap at 6 — the cap IS the format; the
// in-session text field caps at kTextMessageMax (500), the
// protocol bound the receiver enforces by grapheme cluster
// since v0.6.146; the rename field caps at 12, the display
// bound for a list-row alias. The address and device-name
// fields are uncapped by role (free-form text, no bound to
// enforce). Counters deviate in exactly one place: the
// code twins hide theirs (counterText '') because a "3/6"
// count under a fixed-format field is noise, while the two
// other capped fields ride the framework default visible
// counter. maxLengthEnforcement and buildCounter overrides
// are zero app-wide. This ledger pins the census so a new
// cap or counter change fails here first. (Needles carry
// the parameter colon so doc-comment mentions of the word
// maxLength cannot pollute the count.)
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
  test('caps are the role-bound four', () {
    expect(_count('maxLength:'), 4);
    expect(_count('maxLength: 6'), 2);
    expect(_count('maxLength: 12'), 1);
    expect(_count('maxLength: kTextMessageMax'), 1);
  });

  test('only the code twins hide their counter', () {
    expect(_count('counterText'), 2);
    expect(_count("counterText: ''"), 2);
  });

  test('no enforcement or counter-builder override exists', () {
    expect(_count('maxLengthEnforcement'), 0);
    expect(_count('buildCounter'), 0);
  });
}
