// v0.6.278 third-order cross-surface pass #71: the
// home latest-session card is one construction site
// whose subtitle is latestSessionLine (one
// definition, one call); the line's three format
// helpers each have one definition shared by the
// card, the history rows and the share text; and
// all three title sites show the peer name only.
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
  test('one latest card construction site', () {
    expect(_count('_LatestSessionCard'), 3);
    expect(_count('_latest'), 7);
  });

  test('latest line, one definition one call', () {
    expect(_count('latestSessionLine('), 2);
    expect(_count('String latestSessionLine('), 1);
  });

  test('time, duration and fps, one definition each', () {
    expect(_count('formatSessionTime('), 6);
    expect(_count('formatDuration('), 7);
    expect(_count('formatFps('), 7);
  });

  test('titles show the peer name only', () {
    expect(_count('Text(r.peerName)'), 3);
  });
}
