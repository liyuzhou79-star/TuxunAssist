// v0.6.246 third-order cross-surface pass #39: the
// stats message is a one-field report (the
// controller's received fps, sent to the host). It
// is constructed once and branched on once; the
// host writes it into ONE field (_peerFps) through
// a total decode that only accepts positive
// values; and that single field feeds BOTH the
// live fps chip and the session record — the
// number the owner sees during the session is the
// number history keeps. (The queue's 'advisory
// only' guess was wrong: the record consumes it,
// from the same field.)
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
  test('one stats construction, one branch', () {
    expect(_count("'t': 'stats', 'fps': fps"), 1);
    expect(_count("msg['t'] == 'stats'"), 1);
  });

  test('the peer fps field has one writer', () {
    expect(_count('_peerFps = f'), 1);
  });

  test('the record reads the same field', () {
    expect(_count('fps: _peerFps'), 1);
  });

  test('the live chip formats through the one formatter', () {
    expect(_count('formatFps(_peerFps!)'), 1);
  });
}
