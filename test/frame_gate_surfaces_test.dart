// v0.6.240 third-order cross-surface pass #33: the
// four gate states converge at ONE condition in
// the host's frame pump, upstream of capture. When
// it holds, the pump silently sends NOTHING (the
// black screen is the controller's own status
// rendering — no black frame is ever constructed).
// The single 'frame' message construction sits
// downstream of the gate; there is no second send
// path. Capture being stopped by the system is a
// DIFFERENT stop and has its own signal pair
// (capturePaused on/off, v0.6.38) so the controller
// is told instead of left guessing from staleness.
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
  test('the four-state gate condition exists once', () {
    expect(
        _count(
            '_sensitivePaused || _ownerPaused || _menuFrozen || _appHidden'),
        1);
  });

  test('one frame construction in the whole app', () {
    expect(_count("'t': 'frame'"), 1);
  });

  test('the gate sits before capture in the pump', () {
    final src = File('lib/session_pages.dart').readAsStringSync();
    final gate = src.indexOf(
        '_sensitivePaused || _ownerPaused || _menuFrozen || _appHidden');
    final capture = src.indexOf('NativeBridge.captureFrame()');
    expect(gate, greaterThanOrEqualTo(0));
    expect(capture, greaterThan(gate));
  });

  test('capture-stop has its own signal pair', () {
    expect(_count("'t': 'capturePaused', 'on': true"), 1);
    expect(_count("'t': 'capturePaused', 'on': false"), 1);
    expect(_count("msg['t'] == 'capturePaused'"), 1);
  });
}
