import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every dialog in the app is barrier-dismissible
/// (showM3Dialog hardcodes barrierDismissible: true), so
/// a barrier tap or a system-back press completes its
/// future with null. The v0.6.171 set pass tabled all
/// twelve call sites by their null landing (a thirteenth
/// joined in v0.6.205, tabled in its own card) — confirms
/// treat null as cancel, the file offer answers false
/// to the sender, text/rename prompts treat null as
/// "nothing said", display dialogs read no result —
/// and this ledger keeps the set closed: a future
/// dialog added without its landing tabled in the
/// INTERACTION.md card turns this test red. The
/// thirteenth site (v0.6.205 stop menu) tables its null
/// landing in its own card: a dismissal counts as
/// continuing — the menu freeze lifts back to the
/// pre-menu state (live, or still owner-paused). The
/// fourteenth site (v0.6.206 owner alert) reads no
/// result at all: a dismissal closes only the popup,
/// the hidden state continues until the foreground
/// changes. It is the
/// mirror of dialog_scroll_test (which counts the
/// AlertDialog constructions); the two counts must
/// stay equal. Same read-the-source pattern as
/// version_consistency_test; the working directory is
/// the package root in both the local and the CI
/// `flutter test` steps. motion.dart holds the helper's
/// definition, not a call site, so it is not scanned.
void main() {
  test('every showM3Dialog call site has a tabled null landing', () {
    const expected = <String, int>{
      'lib/main.dart': 1,
      'lib/session_pages.dart': 12,
      'lib/countdown_ring.dart': 1,
      // v0.6.207 (settings page): the set-PIN dialog's
      // null lands as "cancelled — nothing stored, the
      // switch stays off"; the verify dialog's null
      // lands as "not a pass — the lock stays on".
      'lib/settings_page.dart': 2,
    };
    var total = 0;
    expected.forEach((path, count) {
      final source = File(path).readAsStringSync();
      final found = 'showM3Dialog<'.allMatches(source).length;
      total += found;
      expect(
        found,
        count,
        reason: '$path gained or lost a dialog call site; '
            'table its null landing in the v0.6.171 '
            'INTERACTION.md card before updating this ledger',
      );
    });
    expect(total, 16,
        reason: 'the dialog call-site count drifted from the '
            'v0.6.171 ledger (and from dialog_scroll_test)');
  });
}
