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
    // One literal per list; none existed in this file before.
    expect(_count('Divider(height: 1, indent: 16, endIndent: 16)'), 2);
    // Both loops run indexed so only between-rows dividers appear.
    expect(_count('.indexed'), 2);
    expect(_count('if (i < _devices.length - 1)'), 1);
    expect(_count('if (i < _recents.length - 1)'), 1);
    // Divider( total in this file: two height-24 section breaks
    // plus the two new hairlines.
    expect(_count('Divider('), 4);
  });
}
