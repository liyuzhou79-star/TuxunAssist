// v0.6.252 third-order cross-surface pass #45: the
// pairing code has THREE copy entrances, and each
// copies the CURRENT code — none captured a
// snapshot at page-open that a regenerate (#6)
// could leave stale. The countdown ring copies its
// widget parameter (rebuilt from live pairing
// state on every build), the demo page reads
// AppState.lastPairing fresh at tap time, and the
// host page reads its live _pairing field at tap
// time. The confirmation snackbar wording is the
// same sentence at all three.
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
  test('the ring copies its live widget parameter', () {
    expect(_count('ClipboardData(text: widget.code)'), 1);
  });

  test('the demo page reads lastPairing fresh at every action', () {
    expect(_count('ClipboardData(text: pairing.code)'), 1);
    // Copy + share + the third demo action — every
    // one re-reads the standing pairing at tap time;
    // none uses a page-open capture.
    expect(_count('final pairing = AppState.lastPairing;'), 3);
  });

  test('the host page reads its live pairing field at every action', () {
    expect(_count('ClipboardData(text: code)'), 1);
    // Copy + share both read _pairing fresh.
    expect(_count('final code = _pairing?.code;'), 2);
  });

  test('one confirmation wording at all three entrances', () {
    expect(_count('配对码已复制。'), 3);
  });
}
