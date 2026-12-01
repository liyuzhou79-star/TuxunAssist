import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every dialog in the app must be able to scroll its
/// content instead of clipping it (v0.6.168): an AlertDialog
/// without `scrollable: true` overflows — content cut off,
/// unreachable — whenever its content outgrows a short or
/// landscape viewport or a large font scale, the dialog
/// form of the user's standing "no clipped content" rule.
/// The fix is uniform (all fourteen constructions carry
/// the flag as their first parameter, where it changes
/// nothing when the content fits), and this ledger keeps
/// it that way: a future dialog added without the flag,
/// or one of the fourteen losing it, turns this test
/// red. Same
/// read-the-source pattern as version_consistency_test;
/// the working directory is the package root in both the
/// local and the CI `flutter test` steps.
void main() {
  test('every AlertDialog construction is scrollable', () {
    const files = <String>[
      'lib/main.dart',
      'lib/session_pages.dart',
      'lib/countdown_ring.dart',
      // The settings page gained its first dialogs with
      // the app lock (v0.6.207): the file list extends
      // with it so the rule stays app-wide.
      'lib/settings_page.dart',
    ];
    var total = 0;
    for (final path in files) {
      final source = File(path).readAsStringSync();
      var from = 0;
      while (true) {
        final at = source.indexOf('AlertDialog(', from);
        if (at < 0) break;
        total++;
        // The flag is the first parameter: it must appear
        // before the next parameter (title:/content:) does.
        final after = source.substring(at, at + 200);
        expect(
          after.startsWith('AlertDialog(\n') &&
              after.contains('scrollable: true,') &&
              after.indexOf('scrollable: true,') < _firstParamEnd(after),
          isTrue,
          reason: '$path has an AlertDialog without '
              'scrollable: true as its first parameter '
              '(near offset $at)',
        );
        from = at + 1;
      }
    }
    expect(total, 16,
        reason: 'the dialog count drifted; update the '
            'v0.6.168 ledger with the new dialog audited '
            '(the thirteenth is the v0.6.205 stop menu, '
            'the fourteenth the v0.6.206 owner alert, '
            'the fifteenth and sixteenth the v0.6.207 '
            'set-PIN and verify-PIN dialogs)');
  });
}

/// Offset of the end of the first parameter slot: whichever
/// of the usual first parameters (title:/content:) appears
/// first after the opening line. The scrollable flag must
/// land before it.
int _firstParamEnd(String after) {
  var end = after.length;
  for (final marker in <String>['title:', 'content:']) {
    final i = after.indexOf(marker);
    if (i >= 0 && i < end) end = i;
  }
  return end;
}
