import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The SnackBar census is pinned as one set (v0.6.176).
/// Every bottom-bar message in the app comes from one
/// of fourteen showSnackBar call sites: three carry an
/// action — all of them the 撤销 undo on a swipe delete
/// (host records, guest records, recent devices) — and
/// the other eleven are plain result reports (copy
/// confirmations, Shizuku hints whose next step lives
/// on the page itself, file-transfer outcomes, the
/// quick-key failure). No site sets a custom duration
/// (all ride the framework default, undo bars
/// included, so the three deletes offer the same
/// regret window), and no queue-management API is
/// called anywhere (bars queue in order). One helper
/// exists — the file-transfer mixin's _snack, whose
/// eight messages are data, not sites; every other
/// site calls ScaffoldMessenger directly next to its
/// trigger. The v0.6.176 pass also aligned the one
/// punctuation exception: every report message ends
/// with 。, and the settings name save now reads
/// '已保存。' like the rest. A new show site, a new
/// action, or a queue call must be tabled in the
/// v0.6.176 INTERACTION.md card first; this test is
/// what notices. Same read-the-source pattern as
/// haptics_test; the working directory is the package
/// root in both the local and the CI `flutter test`
/// steps.
void main() {
  test('snackbar call sites match the v0.6.176 census', () {
    const expectedSites = <String, int>{
      'lib/main.dart': 3,
      'lib/session_pages.dart': 7,
      'lib/countdown_ring.dart': 2,
      'lib/settings_page.dart': 2,
    };
    var total = 0;
    var actions = 0;
    var queueCalls = 0;
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final source = entity.readAsStringSync();
      actions += 'SnackBarAction('.allMatches(source).length;
      queueCalls += 'hideCurrentSnackBar'.allMatches(source).length;
      queueCalls += 'removeCurrentSnackBar'.allMatches(source).length;
      queueCalls += 'clearSnackBars'.allMatches(source).length;
    }
    expectedSites.forEach((path, count) {
      final found =
          'showSnackBar'.allMatches(File(path).readAsStringSync()).length;
      total += found;
      expect(
        found,
        count,
        reason: '$path gained or lost a snackbar site; table '
            'its action, duration and copy in the v0.6.176 '
            'INTERACTION.md card before updating this ledger',
      );
    });
    expect(total, 14,
        reason: 'the snackbar site count drifted from the '
            'v0.6.176 ledger');
    expect(actions, 3,
        reason: 'only the three delete-undo bars carry an '
            'action (v0.6.176); a new action must be tabled '
            'in the card first');
    expect(queueCalls, 0,
        reason: 'no queue-management API is called anywhere '
            '(v0.6.176); bars queue in framework order');
  });

  test('settings save message carries the aligned punctuation', () {
    final source = File('lib/settings_page.dart').readAsStringSync();
    expect(source.contains("Text('已保存。')"), isTrue,
        reason: 'the v0.6.176 alignment: every report message '
            'ends with 。');
    expect(source.contains("Text('已保存')"), isFalse,
        reason: 'the un-punctuated form was the one exception '
            'the v0.6.176 pass removed');
  });
}
