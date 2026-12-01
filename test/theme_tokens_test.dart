// v0.6.181 colour-role and type-scale set pass: colours come from
// scheme roles and sizes from the type scale; the few hand-written
// values left are tabled exceptions, not drift. Read-the-source
// ledger in the icon_vocabulary_test style.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() => const [
      'lib/main.dart',
      'lib/session_pages.dart',
      'lib/settings_page.dart',
      'lib/countdown_ring.dart',
      'lib/motion.dart',
    ].map((p) => File(p).readAsStringSync()).join('\n');

int _count(String needle) => needle.allMatches(_lib()).length;

void main() {
  test('raw colours are only the tabled exceptions', () {
    // Two raw hexes: the theme seed, and the scanner scrim
    // (v0.6.203 — black at 0x66 painted around the scan
    // frame; a painter colour, also tabled in the opacity
    // ledger).
    expect(_count('Color(0x'), 2);
    expect(_lib().contains('seedColor: const Color(0xFF6750A4)'), isTrue);
    expect(_lib().contains('Color(0x66000000)'), isTrue);
    // Scrim black: the shared dialog barrier and the frame-size
    // chip over the live picture. White: the chip's text only.
    expect(_count('Colors.black54'), 2);
    expect(_count('Colors.white'), 1);
    // Danger/warning surfaces all take errorContainer: three swipe
    // backgrounds, the live-session banner, the anti-fraud card.
    expect(_count('colorScheme.errorContainer'), 5);
  });

  test('hand-written font sizes are only the code-entry twins', () {
    // Both pairing-code entry fields (join page and its demo twin)
    // deliberately set 20sp with wide letter spacing for the typed
    // digits. Every other size comes from the type scale — the
    // frame-size chip included (labelSmall since v0.6.181).
    expect(_count('fontSize:'), 2);
    expect(_count('fontSize: 20'), 2);
    // Card titles and emphasized leads all speak titleMedium: the
    // long-standing sixteen plus the three v0.6.181 alignments
    // (anti-fraud lead, anti-fraud card title, about card title).
    // The scan-report card title joined in v0.6.204.
    expect(_count('textTheme.titleMedium'), 20);
  });
}
