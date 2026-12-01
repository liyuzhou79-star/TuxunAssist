import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The haptic census is pinned by tier (v0.6.174).
/// Every buzz in the app is one of seventeen call
/// sites in three tiers: selectionClick for value
/// changes (settings segmented + switches, the
/// controller's quick keys, the hidden-apps mode
/// segmented + auto-home switch — v0.6.206),
/// lightImpact for the
/// user's own deliberate actions and for session
/// events on the side that may not be watching
/// (hero cards, connect, start sharing, scanner
/// success, controller page-open, host peer-bye and
/// peer-lost, the stop menu opening — v0.6.205), and
/// mediumImpact for the three
/// attention-grade events that can arrive while
/// nobody is looking at the page (an incoming
/// request, the pairing code expiring, the owner
/// alert for a listed app opening — v0.6.206; each
/// exactly once). A new call site, or one changing
/// tier, must be tabled in the v0.6.174
/// INTERACTION.md card first; this test is what
/// notices. Same read-the-source pattern as
/// dialog_scroll_test; the working directory is
/// the package root in both the local and the CI
/// `flutter test` steps.
void main() {
  test('haptic call sites match the v0.6.174 census by tier', () {
    const expected = <String, int>{
      'HapticFeedback.lightImpact()': 8,
      'HapticFeedback.selectionClick()': 6,
      'HapticFeedback.mediumImpact()': 3,
    };
    final counts = <String, int>{for (final k in expected.keys) k: 0};
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final source = entity.readAsStringSync();
      for (final kind in expected.keys) {
        counts[kind] = counts[kind]! + kind.allMatches(source).length;
      }
    }
    expected.forEach((kind, count) {
      expect(counts[kind], count,
          reason: 'the $kind census drifted from the v0.6.174 '
              'ledger; table the new or changed site in the '
              'INTERACTION.md card before updating this count');
    });
  });
}
