// v0.6.183 corner-radius set pass: shapes come from the theme
// (cards 24, dialogs 28, buttons 20, inputs 16) and no widget
// overrides them. The only hand-written radii are small-element
// geometry. Read-the-source ledger in the theme_tokens_test style.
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
  test('the four shape steps live only in the theme', () {
    expect(_count('BorderRadius.circular(24)'), 1); // card
    expect(_count('BorderRadius.circular(28)'), 1); // dialog
    expect(_count('BorderRadius.circular(20)'), 2); // filled + outlined
    expect(_count('BorderRadius.circular(16)'), 3); // input borders
    // Every RoundedRectangleBorder in the app is one of those four
    // theme definitions — no widget carries its own shape.
    expect(_count('RoundedRectangleBorder'), 4);
  });

  test('hand-written radii are only small-element geometry', () {
    // Title-row app-icon squircle clip and the on-video frame-size
    // chip.
    expect(_count('BorderRadius.circular(8)'), 2);
    // The tappable pairing QR's ripple clip, sized to the QR image
    // inside its card, plus the hidden-apps icon clip (v0.6.313):
    // the 40x40 placeholder square and the ClipRRect around the
    // system icon.
    expect(_count('BorderRadius.circular(12)'), 3);
  });
}
