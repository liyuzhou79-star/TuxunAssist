// v0.6.281 third-order cross-surface pass #74: the
// destructive confirm style is one definition with
// six calls. Every delete/clear confirm dialog's
// confirm button goes through _destructiveConfirmStyle
// (error fill); no dialog writes its own danger
// colour, and every other dialog confirm stays
// primary-filled.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n');

int _count(String needle) => needle.allMatches(_lib()).length;

void main() {
  test('one definition, six calls', () {
    expect(_count('_destructiveConfirmStyle('), 7);
    final session = File('lib/session_pages.dart').readAsStringSync();
    expect(
      'ButtonStyle _destructiveConfirmStyle(BuildContext context)'
          .allMatches(session)
          .length,
      1,
    );
    expect('_destructiveConfirmStyle(ctx)'.allMatches(session).length, 6);
  });

  test('error fill lives only inside the helper', () {
    // The only error-coloured button fill in the app.
    expect(_count('backgroundColor: scheme.error'), 1);
    final session = File('lib/session_pages.dart').readAsStringSync();
    final start = session.indexOf('_destructiveConfirmStyle');
    final helper = session.substring(start, start + 400);
    expect(helper.contains('FilledButton.styleFrom'), isTrue);
    expect(helper.contains('backgroundColor: scheme.error'), isTrue);
    expect(helper.contains('foregroundColor: scheme.onError'), isTrue);
  });

  test('the six calls are the six destructive dialogs', () {
    // Three deletes + three clears, pinned by name so a
    // seventh destructive dialog cannot hide behind the count.
    final session = File('lib/session_pages.dart').readAsStringSync();
    expect("'删除这条协助记录？'".allMatches(session).length, 2);
    expect("'清除协助记录？'".allMatches(session).length, 2);
    expect("'清除最近设备？'".allMatches(session).length, 1);
    expect("'删除这条设备记录？'".allMatches(session).length, 1);
  });
}
