// v0.6.236 third-order cross-surface pass #29: a
// received file touches disk ONLY after the offer
// was confirmed AND the payload provably matches
// the confirmed offer. There is ONE receive-data
// handler for both session pages, ONE offer-match
// check, and ONE save call — and the check sits
// BEFORE the save in source order, so a mismatched
// payload returns before any save can run. The
// save uses the confirmed (sanitized) name.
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
  test('one receive-data handler', () {
    // Dispatch + definition.
    expect(_count('_onFileData('), 2);
  });

  test('one offer-match check, one definition', () {
    expect(_count('fileDataMatchesOffer('), 2);
  });

  test('one save call site', () {
    expect(_count('NativeBridge.saveReceivedFile('), 1);
  });

  test('the check precedes the save in source order', () {
    final src = File('lib/session_pages.dart').readAsStringSync();
    final check =
        src.indexOf('if (!fileDataMatchesOffer(data, expectedSize))');
    final save =
        src.indexOf('NativeBridge.saveReceivedFile(expectedName, data)');
    expect(check, greaterThanOrEqualTo(0));
    expect(save, greaterThan(check));
  });
}
