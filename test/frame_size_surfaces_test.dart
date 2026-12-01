// v0.6.216 third-order cross-surface pass #9: the received
// frame's size is one fact with one chain — measured by
// the host's capture pipeline, sent once in the frame
// message's w/h fields, and written on the controller
// ONLY through frameDimOr (positive values only, a bad
// value keeps the previous good one). It is rendered as
// text at exactly one place, the resolution badge, and
// the same pair feeds the aspect computation behind the
// gesture box, so what is shown and what is tapped can
// never disagree. The stream-quality TARGET widths live
// only in settings and their label helper — on the other
// phone — and can never be presented as the actual size.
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
  test('frame size enters through one validated gate', () {
    // Definition + the width assignment + the height
    // assignment in the frame-message branch.
    expect(_count('frameDimOr('), 3);
    expect(_count('_frameW = frameDimOr'), 1);
    expect(_count('_frameH = frameDimOr'), 1);
    // The host sends the measured size at one point.
    expect(_count("'w': frame['width']"), 1);
    expect(_count("'h': frame['height']"), 1);
  });

  test('the badge is the only place a size becomes text', () {
    expect(_count('\$_frameW × \$_frameH'), 1);
    // No surface even names the concept in words.
    expect(_count('分辨率'), 0);
    expect(_count('帧尺寸'), 0);
  });

  test('target widths stay in the settings vocabulary', () {
    // Label helper definition + the diagnostics reference;
    // the badge never consults it.
    expect(_count('streamQualityLabel('), 2);
  });

  test('aspect and badge share the same pair', () {
    // The gesture box aspect reads the identical fields
    // the badge prints (both guarded by the same > 0 rule).
    expect(_count('_frameW > 0 && _frameH > 0'), 2);
    expect(_count('_frameW / _frameH'), 1);
  });
}
