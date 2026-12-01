import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Progress indicators as one set (v0.6.202, the closing
/// pass of the second-order set-pass family). The app has
/// exactly six CircularProgressIndicators in three roles:
/// the one determinate gauge (the countdown ring, value-
/// driven, strokeWidth 3), three small in-button busy
/// spinners (strokeWidth 2.5 in 20dp boxes: the connect
/// button and the two file-send confirm faces), and two
/// full-area placeholder faces at the default stroke (the
/// permissions first-frame gate and the scanner start
/// cover — composition twins, Center > Column > spinner
/// + 12 gap + one line; the scanner face moved from the
/// library placeholder to the page's own overlay cover
/// in v0.6.203, same composition, same counts). LinearProgressIndicator
/// and RefreshProgressIndicator are zero by design: file
/// transfer is whole-file confirm-based (no chunked
/// progress exists to show) and no list is pull-to-refresh
/// (all data is local, fresh on page entry). The same
/// pass records three zero-by-design widget families —
/// Chip, BottomSheet, Drawer appear nowhere in lib/, not
/// even as substrings. The stroke steps were first tabled
/// in v0.6.186 and the busy faces in v0.6.178; this ledger
/// is the set-level pin. Same read-the-source pattern as
/// loading_busy_test; the working directory is the
/// package root in both the local and the CI `flutter
/// test` steps.
void main() {
  final ring = File('lib/countdown_ring.dart').readAsStringSync();
  final mainDart = File('lib/main.dart').readAsStringSync();
  final session = File('lib/session_pages.dart').readAsStringSync();
  final libAll = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .map((f) => f.readAsStringSync())
      .join('\n');

  int count(String haystack, String needle) =>
      haystack.split(needle).length - 1;

  test('circular indicator census per file', () {
    expect(count(ring, 'CircularProgressIndicator('), 1,
        reason: 'the countdown ring is the one determinate arc');
    expect(count(mainDart, 'CircularProgressIndicator('), 1,
        reason: 'main.dart carries only the permissions gate face');
    expect(count(session, 'CircularProgressIndicator('), 4,
        reason: 'connect button + scanner start cover + the two '
            'file-send busy faces');
  });

  test('the one determinate arc and the two stroke steps', () {
    expect(count(ring, 'value: value'), 1,
        reason: 'the ring is driven by the TweenAnimationBuilder '
            'value; every other indicator is indeterminate');
    expect(count(libAll, 'strokeWidth: 3'), 1,
        reason: 'the gauge step exists only on the countdown ring');
    expect(count(libAll, 'strokeWidth: 2.5'), 3,
        reason: 'the small-spinner step: connect button + the two '
            'file-send busy faces');
  });

  test('placeholder faces are wording twins', () {
    expect(count(mainDart, '正在检查权限…'), 1,
        reason: 'the permissions gate face line');
    expect(count(session, '正在打开相机…'), 1,
        reason: 'the scanner start-cover face line');
  });

  test('zero-by-design indicator and widget families', () {
    expect(count(libAll, 'LinearProgressIndicator'), 0,
        reason: 'no bar-shaped progress exists to show');
    expect(count(libAll, 'RefreshProgressIndicator'), 0,
        reason: 'no pull-to-refresh surface exists');
    expect(count(libAll, 'Chip'), 0,
        reason: 'no chip family anywhere — no filter/tag surface');
    expect(count(libAll, 'Sheet'), 0,
        reason: 'no bottom sheet — confirmations ride dialogs');
    expect(count(libAll, 'Drawer'), 0,
        reason: 'no drawer — navigation is the single home list');
  });
}
