// v0.6.380 third-order cross-surface pass #167: the '协助别人'
// wording — 6 occurrences, one meaning: the controller side
// (going to help someone else). One was unpinned and is newly
// pinned by this pass: the auto-connect comment (main:177,
// 'auto-connect, exactly like tapping 协助别人 by hand.').
// The rest were already pinned by widget, home, record_role,
// history_sections, appbar, dialog_title, clear, and
// assist_record tests (cross-checked, not re-pinned here
// except as census counts). Counts are occurrences; all six
// sit on separate lines.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n');

int _count(String region, String needle) =>
    needle.allMatches(region).length;

void main() {
  test('total: 6 协助别人 across the library', () {
    expect(_count(_lib(), '协助别人'), 6);
  });

  test('newly pinned: auto-connect comment', () {
    final src = _lib();
    expect(_count(src, 'tapping 协助别人 by hand'), 1);
  });

  test('quoted titles, settings row and clear sentence', () {
    final src = _lib();
    expect(_count(src, "'协助别人'"), 3);
    expect(
        _count(src, '协助记录：被协助 \$hostCount 条 · 协助别人 \$guestCount 条'),
        1);
    expect(_count(src, '只清除这台手机上「你协助别人」的记录。'), 1);
  });
}
