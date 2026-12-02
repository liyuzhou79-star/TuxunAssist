// v0.6.244 third-order cross-surface pass #37: the
// receiver's expect state (_expectFile +
// _pendingFileName + _pendingFileSize) is armed at
// exactly ONE point — the confirm path, which
// writes all three together — and disarmed
// symmetrically at three points (expect-timer
// expiry, page teardown, data consumption), each
// clearing all three. A fileData arriving while
// unarmed is dropped at the handler's first line
// (#29), so expectations can never be half-set or
// overwritten by a second in-flight offer.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

int _inFile(String needle) => needle
    .allMatches(File('lib/session_pages.dart').readAsStringSync())
    .length;

void main() {
  test('the expectation is armed at one point only', () {
    expect(_inFile('_expectFile = true'), 1);
  });

  test('disarm points are the declaration plus three clears', () {
    expect(_inFile('_expectFile = false'), 4);
  });

  test('the pending name is set and cleared in the same shape', () {
    // Declaration + arm + three clears.
    expect(_inFile('_pendingFileName = '), 5);
  });

  test('the pending size mirrors the name exactly', () {
    expect(_inFile('_pendingFileSize = '), 5);
  });
}
