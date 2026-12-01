import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every icon-only control must carry a spoken name
/// (v0.6.173). An IconButton's screen-reader label
/// comes from its tooltip; ten of the eleven had one
/// and the permissions page's refresh button did not.
/// The four text-less image surfaces had no semantic
/// declaration at all: the tappable pairing QR (now a
/// Semantics button named 放大配对二维码), the big-QR
/// dialog's code (semanticsLabel), the controller's
/// frame image (semanticLabel), and the decorative
/// title-row app icon (excluded from semantics, it
/// sits next to the wordmark text). This ledger pins
/// all of it: a new IconButton without a tooltip in
/// its construction window, or any of the four
/// declarations removed, turns this test red. Same
/// read-the-source pattern as dialog_scroll_test;
/// the working directory is the package root in both
/// the local and the CI `flutter test` steps.
void main() {
  test('every IconButton carries a tooltip', () {
    const files = <String>['lib/main.dart', 'lib/session_pages.dart'];
    var total = 0;
    for (final path in files) {
      final source = File(path).readAsStringSync();
      var from = 0;
      while (true) {
        final at = source.indexOf('IconButton(', from);
        if (at < 0) break;
        total++;
        final next = source.indexOf('IconButton(', at + 1);
        final end = next < 0
            ? (at + 400 > source.length ? source.length : at + 400)
            : (next < at + 400 ? next : at + 400);
        expect(
          source.substring(at, end).contains('tooltip:'),
          isTrue,
          reason: '$path has an IconButton without a tooltip '
              'near offset $at; icon-only controls need a '
              'spoken name (v0.6.173)',
        );
        from = at + 1;
      }
    }
    expect(total, 9,
        reason: 'the IconButton count drifted; table the new '
            'button\'s spoken name in the v0.6.173 ledger '
            '(the scanner pair left the family in v0.6.203, '
            'graduating to labelled bottom-bar buttons)');
  });

  test('the four image-surface declarations are in place', () {
    final session = File('lib/session_pages.dart').readAsStringSync();
    expect(session.contains("label: '放大配对二维码'"), isTrue,
        reason: 'the tappable pairing QR lost its Semantics name');
    expect(session.contains("semanticsLabel: '配对二维码'"), isTrue,
        reason: 'the big-QR dialog code lost its semanticsLabel');
    expect(session.contains("semanticLabel: '对方的屏幕画面'"), isTrue,
        reason: 'the controller frame lost its semanticLabel');
    final main = File('lib/main.dart').readAsStringSync();
    expect(main.contains('excludeFromSemantics: true'), isTrue,
        reason: 'the decorative title icon is back in semantics');
    expect(main.contains("tooltip: '刷新状态'"), isTrue,
        reason: 'the permissions refresh button lost its tooltip');
  });
}
