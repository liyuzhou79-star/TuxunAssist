// v0.6.187 opacity set pass: the app writes opacity by hand in
// exactly four values, each with its role — the 0.38 expired-face
// family (one fact, three surfaces), the theme input fill at
// 0.45, and the hero-card tint pair 0.12/0.85 inside the one
// shared hero widget. v0.6.203 adds a fifth site in hex-literal
// form: the scanner scrim (black at 0x66) painted around the
// scan frame — a painter colour, not a widget opacity, tabled
// here so the alpha census stays complete. The QR dims are twins in spec (target
// 0.38, 200 ms, emphasized family, reduced-motion zero) with
// different mechanisms by surface: the long-lived pairing card
// animates the property, the big-QR dialog rides its family's
// keyed face swap with a static Opacity child. This ledger pins
// the census so a one-off alpha fails here first.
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
  test('the expired face is one value in three written forms', () {
    // Big-code dialog digits: colour form.
    expect(_count('withOpacity(0.38)'), 1);
    // All three QR surfaces: the same ternary to the same
    // target (the scan-report QR joined in v0.6.204 — its
    // token dies with the pairing, so it dims with it).
    expect(_count('opacity: expired ? 0.38 : 1.0'), 3);
  });

  test('the QR dim mechanisms stay tabled by surface', () {
    // The two card QRs: implicit property animation.
    expect(_count('AnimatedOpacity('), 2);
    // Big-QR dialog: static child of the keyed face swap.
    expect(_count(' Opacity('), 1);
  });

  test('the remaining hand-written values are one site each', () {
    expect(_count('withOpacity(0.45)'), 1); // theme input fill
    expect(_count('withOpacity(0.12)'), 1); // hero avatar tint
    expect(_count('withOpacity(0.85)'), 1); // hero subtitle
    expect(_count('withOpacity('), 4); // no fifth hand-written alpha
  });

  test('the scanner scrim is the one hex-literal alpha', () {
    expect(_count('Color(0x66000000)'), 1);
  });

  test('stock black54 stays at its two tabled roles', () {
    // Dialog barrier + on-video frame-size chip (v0.6.181).
    expect(_count('black54'), 2);
  });

  test('no other alpha spelling exists anywhere', () {
    expect(_count('withAlpha'), 0);
    expect(_count('fromRGBO'), 0);
  });
}
