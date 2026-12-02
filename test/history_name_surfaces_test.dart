// v0.6.234 third-order cross-surface pass #27: a
// peer's name means different things on different
// surfaces, by design. The recent list shows the
// CURRENT name (alias-aware displayName, #26);
// session history shows the name AS IT WAS — a
// snapshot (peerName) written once at session end
// and rendered verbatim, so renaming an alias can
// never rewrite history. The alias-aware getter
// must therefore never appear in history rendering.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

int _inFile(String path, String needle) =>
    needle.allMatches(File(path).readAsStringSync()).length;

void main() {
  test('history rendering never consults the alias', () {
    // The history page lives in main.dart; it renders
    // the stored snapshot, never displayName.
    expect(_inFile('lib/main.dart', 'displayName'), 0);
  });

  test('the getter is defined once, inside the store file', () {
    // RecentDevice and the history store share
    // history.dart; the only displayName there is
    // the definition itself.
    expect(_inFile('lib/history.dart', 'displayName'), 1);
  });

  test('the snapshot is serialized at exactly one point', () {
    expect(_inFile('lib/history.dart', "'peer': peerName"), 1);
  });

  test('the decode fallback is the short legacy form', () {
    // Corrupt/legacy records decode to '对方' — a
    // decode tolerance, distinct from the unnamed
    // peer placeholder '对方设备' (#4).
    expect(
        _inFile('lib/history.dart', "peer is String ? peer : '对方'"), 1);
  });
}
