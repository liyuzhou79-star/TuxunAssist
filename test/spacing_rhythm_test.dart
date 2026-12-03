// v0.6.182 spacing-rhythm set pass: paddings and gaps speak one
// rhythm (page 16, card padding 16, block gaps 4/8/12/16, section
// break 20). The off-rhythm values that remain are tabled families,
// not drift. Read-the-source ledger in the theme_tokens_test style.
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
  test('the v0.6.182 drift forms are gone', () {
    // Home hero-stack gaps were the only card-stack gaps outside
    // {12, 16, 20}; the hero padding (22, 26) exceeded the design
    // card's own 16-24 card-padding range and its avatar gap 18 was
    // an app-wide singleton; the host banner's fps line had the
    // app's only sub-4 spacing.
    expect(_count('SizedBox(height: 14'), 0);
    expect(_count('SizedBox(width: 18'), 0);
    expect(_count('horizontal: 22, vertical: 26'), 0);
    expect(_count('EdgeInsets.only(top: 2)'), 0);
    // The hero now sits at the top of the carded range.
    expect(_count('horizontal: 24, vertical: 24'), 1);
  });

  test('the rhythm standards hold their counts', () {
    // Card padding is one value everywhere (the scanner's
    // bottom control bar joined in v0.6.203, the scan-report
    // card in v0.6.204); the 24 pair is the two centred
    // placeholder faces (scanner error, frame wait).
    // The hidden-apps page (v0.6.206) added five: its
    // list padding, mode card, two picker faces, note card.
    expect(_count('EdgeInsets.all(16)'), 39);
    // The lock face (v0.6.207) joined the 24 faces.
    expect(_count('EdgeInsets.all(24)'), 3);
    // Block gaps: the two card steps plus the micro steps.
    // Height 12 gained one net site in v0.6.203: the scanner
    // start face moved (+1 cover, −1 library placeholder)
    // and its control bar added one.
    // v0.6.204 (scan-report card + request annotation +
    // join tail hint) moved five needles: height 12 +2
    // (the card's two state branches), height 16 +1 (the
    // card's section break), height 8 +1 (its title gap),
    // height 4 +1 (the annotation gap), width 8 +2 (its
    // two icon rows).
    // v0.6.314 (set-PIN dialog): height 12 +2, the two
    // new gaps un-fusing its stacked fields.
    // v0.6.315 (host banner one-row actions): height 8 +1
    // (the paused face's gap between resume and the row),
    // width 8 +2 (the compact row's two inner gaps).
    // v0.6.317 (pairing cards two rows): height 8 +2 (one
    // between-rows gap per card), width 8 +6 (three inner
    // gaps per card: two on the code row, one on the
    // display row).
    expect(_count('SizedBox(height: 12'), 37);
    // The lock face's three column gaps joined in v0.6.207.
    expect(_count('SizedBox(height: 16'), 21);
    expect(_count('SizedBox(height: 8'), 34);
    expect(_count('SizedBox(height: 4'), 17);
    expect(_count('SizedBox(width: 8'), 32);
  });

  test('the deliberate off-rhythm families keep their counts', () {
    // Small-icon (16-18dp) inline rows: elapsed timer, controller
    // lock status, accessibility hint.
    expect(_count('SizedBox(width: 6'), 3);
    // Text-list item gaps: the anti-fraud numbered list and the
    // about bullet list, twins with an 8 title gap. The eighth
    // hit is a substring trap, tabled: the lock face's
    // SizedBox(height: 64) top gap matches this needle's prefix
    // (v0.6.207 — the same trap family as width: 18 vs 180).
    expect(_count('SizedBox(height: 6'), 8);
    // Medium-visual rows: title app icon, discovery icon, connect
    // spinner, countdown ring — the gap scales with the visual.
    expect(_count('SizedBox(width: 10'), 4);
    // Section breaks: home lower group, permissions optional
    // section.
    expect(_count('SizedBox(height: 20'), 2);
  });
}
