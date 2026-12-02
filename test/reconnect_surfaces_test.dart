// v0.6.269 third-order cross-surface pass #62: the reconnect
// wording — one pure function (reconnectStatusText, one
// definition, one call in the 'reconnecting' branch of
// _statusText), one flag written in exactly one place and
// cleared in two, one deadline computed in one place, and the
// controls gate reading the same flag the status text does.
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
  test('one reconnect-wording function, one call', () {
    expect(_count('reconnectStatusText('), 2);
    expect(_count('String reconnectStatusText('), 1);
    expect(_count('正在重连'), 2);
  });

  test('one flag, set once, cleared twice', () {
    expect(_count('_reconnecting'), 9);
    expect(_count('bool _reconnecting = false;'), 1);
    // Three occurrences of the assignment text: the declaration
    // above plus one clear on success and one on failure.
    expect(_count('_reconnecting = false;'), 3);
  });

  test('one deadline, one gate, both read the same flag', () {
    expect(_count('_reconnectDeadline'), 5);
    expect(_count('DateTime? _reconnectDeadline;'), 1);
    // Five mentions of the gate: definition, _inputLive, the
    // two send buttons, and one doc line naming it.
    expect(_count('_controlsLive'), 5);
    expect(
        _count('bool get _controlsLive => !_peerGone && !_reconnecting;'),
        1);
  });
}
