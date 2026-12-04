// v0.6.379 third-order cross-surface pass #166: the '协助记录'
// wording — 12 occurrences, one meaning: each side's own
// session history. One was unpinned and is newly pinned by
// this pass: the settings row (settings_page:392,
// '协助记录：被协助 $hostCount 条 · 协助别人 $guestCount 条').
// The rest were already pinned by history, history_share,
// dialog_labels, destructive_confirm, history_sections,
// dialog_title, clear, delete, join_page, delete_confirm,
// snackbar, and history_empty tests (cross-checked, not
// re-pinned here except as census counts). Counts are
// occurrences; all twelve sit on separate lines.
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
  test('total: 12 协助记录 across the library', () {
    expect(_count(_lib(), '协助记录'), 12);
  });

  test('newly pinned: settings row with both counts', () {
    final src = _lib();
    expect(
        _count(src, '协助记录：被协助 \$hostCount 条 · 协助别人 \$guestCount 条'),
        1);
  });

  test('share title and twin pairs', () {
    final src = _lib();
    expect(_count(src, 'TuxunAssist 协助记录'), 1);
    expect(_count(src, '清除协助记录？'), 2);
    expect(_count(src, '已删除一条协助记录。'), 2);
    expect(_count(src, "Text('协助记录',"), 2);
    expect(_count(src, '还没有协助记录。'), 2);
    expect(_count(src, '删除这条协助记录？'), 2);
  });
}
