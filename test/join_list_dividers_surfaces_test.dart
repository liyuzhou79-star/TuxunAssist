// v0.6.316 user-directed capsule sweep, join page: the discovered
// devices and recent devices lists had no separators between rows.
// Both now interleave the same indent-16 hairline the home entry
// card uses. Read-the-source ledger in the theme_tokens_test style.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _src() => File('lib/session_pages.dart').readAsStringSync();

int _count(String needle) => needle.allMatches(_src()).length;

void main() {
  test('both join lists interleave the indent-16 hairline', () {
    // One literal per list; the history sections added two
    // more of the same form in v0.6.318, so the file total
    // is four.
    expect(_count('Divider(height: 1, indent: 16, endIndent: 16)'), 4);
    // Both loops run indexed so only between-rows dividers appear;
    // the history sections added two more .indexed loops in v0.6.318.
    expect(_count('.indexed'), 4);
    expect(_count('if (i < _devices.length - 1)'), 1);
    expect(_count('if (i < _recents.length - 1)'), 1);
    // Divider( total in this file: two height-24 section breaks
    // plus two join hairlines plus two history hairlines.
    expect(_count('Divider('), 6);
  });
}
