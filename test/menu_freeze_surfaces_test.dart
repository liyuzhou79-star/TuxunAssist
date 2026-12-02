// v0.6.239 third-order cross-surface pass #32: the
// stop-menu freeze (_menuFrozen, v0.6.205) is the
// third gate state beside the owner pause (#31)
// and the app-hidden verdict. It is set at exactly
// one point (menu opens — input freezes BEFORE the
// owner chooses anything) and cleared on every
// menu exit (pause choice, end choice, dismiss),
// both consumers read it OR-ed with the pause, and
// it never crosses the wire: no signal type exists
// for it, the controller simply feels input stop.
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
  test('the freeze is set at one point only', () {
    expect(_count('_menuFrozen = true'), 1);
  });

  test('every menu exit unfreezes', () {
    // Declaration + the three menu exits (pause,
    // end, dismiss).
    expect(_count('_menuFrozen = false'), 4);
  });

  test('both consumers read freeze together with pause', () {
    // Status derivation + the frame/input gate.
    expect(_count('_ownerPaused || _menuFrozen'), 2);
  });

  test('the freeze never leaves the host page', () {
    var files = 0;
    for (final f in Directory('lib')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      if (f.readAsStringSync().contains('_menuFrozen')) files++;
    }
    expect(files, 1);
  });
}
