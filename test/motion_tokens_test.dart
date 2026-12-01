// v0.6.185 motion duration & curve set pass: every animation in
// the app rides the tokens in lib/motion.dart — three curves and
// the motionDuration reduced-motion gate. This ledger pins the
// census so a future animation that hardcodes a duration, picks
// a framework curve, or forgets its exit duration fails here
// first. Functional timing (timers, timeouts, delays) is not
// motion and is deliberately not counted.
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
  test('curves live only as the three motion.dart tokens', () {
    expect(_count('Curves.'), 0);
    // The only Cubic literals are the three token definitions.
    expect(_count('Cubic('), 3);
    expect(_count('switchInCurve: kEmphasizedDecelerate'), 1);
    expect(_count('switchOutCurve: kEmphasizedAccelerate'), 1);
    // Token definition + dialog reverseCurve.
    expect(_count('kEmphasizedAccelerate'), 3);
    // Token definition + the one hero press-release site.
    expect(_count('kPressRelease'), 2);
  });

  test('every curve parameter is the emphasized decelerate', () {
    // fadeSwitch/dialog/entrance internals in motion.dart (2),
    // countdown ring (1), session pages (10 after the QR-dim fix),
    // main (3 curve: sites + the hero press ternary is counted
    // under kPressRelease above, not here).
    expect(_count('curve: kEmphasizedDecelerate'), 16);
  });

  test('animation durations route through the reduced-motion gate', () {
    // No raw duration argument on any animated widget; the two
    // const exceptions are controllers gated by their own
    // disableAnimations checks: Entrance's in motion.dart and
    // the scanner sweep's (v0.6.203, Entrance-shaped twin).
    expect(_count('duration: Duration('), 0);
    expect(_count('duration: const Duration'), 2);
    // The duration steps by role.
    expect(_count('motionDuration(context, 160)'), 1); // hero press
    expect(_count('motionDuration(context, 300)'), 8); // size x5, raw switchers x3
    expect(_count('motionDuration(context, 600)'), 2); // smoothing twins
    // 200 appears once as a forward duration (QR dim) and three
    // times as the raw switchers' reverse duration below.
    expect(_count('motionDuration(context, 200)'), 4);
  });

  test('fadeSwitch call sites use only the 200/300 steps', () {
    expect(_count('ms: 200'), 14);
    expect(_count('ms: 300'), 3);
  });

  test('exits run at two thirds of the entrance', () {
    // fadeSwitch derives its reverse from the entrance value.
    expect(_count('reverseDuration: motionDuration(context, (ms * 2) ~/ 3)'), 1);
    // The three raw AnimatedSwitchers state the same 200 of 300
    // explicitly (v0.6.185); AnimatedSize stays symmetric by role.
    expect(_count('reverseDuration: motionDuration(context, 200)'), 3);
    expect(_count('reverseDuration'), 4);
  });

  test('the animated-widget census stays the tabled set', () {
    expect(_count('AnimatedSwitcher('), 4); // fadeSwitch internal + 3 raw
    expect(_count('AnimatedSize('), 5);
    expect(_count('TweenAnimationBuilder'), 2);
    expect(_count('AnimatedOpacity('), 1);
    expect(_count('AnimatedScale('), 1);
    // Entrance (motion.dart) + the scanner sweep (v0.6.203).
    expect(_count('AnimationController('), 2);
  });
}
