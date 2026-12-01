// v0.6.217 third-order cross-surface pass #10: the live
// elapsed clock is ONE widget (_SessionElapsed) used by
// both session pages — no hand-rolled second ticker. Its
// anchor and the page's record anchor are two captures
// taken in the same page-open moment (state creation vs
// first build), so they agree to within the one-second
// truncation; and the pair resets together — the
// controller's in-page reconnect resets neither, a host
// resume leg (a new page) resets both — so the live
// clock and the eventually recorded duration can never
// run on different anchors.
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
  test('one clock widget, two session surfaces', () {
    // Constructor declaration + host card + controller row.
    expect(_count('_SessionElapsed('), 3);
    // The one computation, formatted by the shared helper.
    expect(
        _count('formatDuration(DateTime.now().difference(_start)'), 1);
    expect(_count('已进行 '), 1);
  });

  test('anchors: one widget anchor, two page anchors', () {
    expect(_count('final DateTime _start = DateTime.now();'), 1);
    expect(_count('final DateTime _startedAt = DateTime.now();'), 2);
  });

  test('the clock ticks once per second in one place', () {
    // The widget's own periodic timer is the only 1 s
    // ticker dedicated to elapsed display.
    expect(_count('class _SessionElapsedState'), 1);
  });

  test('no second elapsed computation exists', () {
    // Any other difference(_start) reader would be a
    // second clock on a different anchor.
    expect(_count('difference(_start)'), 1);
  });
}
