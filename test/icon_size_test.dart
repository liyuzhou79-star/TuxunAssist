// v0.6.184 icon-size set pass: the app has no IconTheme and no
// iconSize override anywhere, so every icon rides the framework
// default of 24 unless it carries an explicit size. The explicit
// set is small and role-bound; this ledger pins it so a one-off
// size on some future surface fails here first. fontSize literals
// are neutralised before counting so type-scale values cannot
// pollute the size census.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n')
    .replaceAll('fontSize', 'fontSIZE');

int _count(String needle) => needle.allMatches(_lib()).length;

void main() {
  test('no size override exists anywhere', () {
    expect(_count('IconTheme'), 0);
    expect(_count('iconSize'), 0);
  });

  test('the kept explicit sizes are the role-bound set', () {
    // Small inline status family: elapsed timer + accessibility
    // hint at 16, the controller status-row lock at 18.
    // The host banner's compact action row (v0.6.315) adds
    // four at 16: live + paused disconnect, text, file.
    // The two pairing cards (v0.6.317) add ten at 16: five
    // action icons per card.
    expect(_count('size: 16'), 16);
    expect(_count('Icons.lock, size: 18'), 1);
    // Home hero glyph inside its avatar.
    expect(_count('size: 30'), 1);
    // Anti-fraud lead warning glyph.
    expect(_count('size: 36'), 1);
    // Placeholder faces: scanner error + waiting for first frame.
    expect(_count('size: 44'), 2);
    // Adjacent, not icons: the two 180 QR images (pairing
    // card + scan-report card, spec twins since v0.6.204).
    expect(_count('size: 180'), 2);
  });

  test('the private small scales removed in this pass stay gone', () {
    // Received-text card header (was 20) and its two action icons
    // (were comma-form 18, like the two history empty faces).
    expect(_count('size: 20'), 0);
    expect(_count('size: 18,'), 0);
  });
}
