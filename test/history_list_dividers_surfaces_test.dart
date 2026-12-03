// v0.6.318 user-directed capsule sweep, history pages: both
// session-history sections had no separators between rows. Both
// now interleave the same indent-16 hairline the join lists use.
// Read-the-source ledger in the theme_tokens_test style.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _src() => File('lib/session_pages.dart').readAsStringSync();

int _count(String needle) => needle.allMatches(_src()).length;

void main() {
  test('both history sections interleave the indent-16 hairline', () {
    // Two new literals (one per section) on top of the two
    // join-list literals from v0.6.316.
    expect(_count('Divider(height: 1, indent: 16, endIndent: 16)'), 4);
    // Both loops run indexed so only between-rows dividers appear.
    expect(_count('.indexed'), 4);
    expect(_count('if (i < _hostHistory.length - 1)'), 1);
    expect(_count('if (i < _guestHistory.length - 1)'), 1);
    // Divider( total in this file: two height-24 section breaks
    // plus two join hairlines plus two history hairlines.
    expect(_count('Divider('), 6);
  });
}
