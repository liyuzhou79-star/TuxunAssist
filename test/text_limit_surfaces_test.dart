// v0.6.226 third-order cross-surface pass #19: the
// in-session text cap is ONE constant (500) counted in
// grapheme clusters at every face — the input field's
// maxLength (sender side: typing simply stops, nothing
// is sent half-cut) and the receiver-side
// truncateTextMessage at both roles' receive points
// (a non-conforming peer's over-long text is capped
// at the same limit, in the same unit, and cluster
// truncation never splits a surrogate pair; a
// conforming message always passes unchanged).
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
  test('one cap constant', () {
    expect(_count('const int kTextMessageMax = 500;'), 1);
    // Definition + doc reference + two uses inside the
    // truncator + the field's maxLength.
    expect(_count('kTextMessageMax'), 5);
  });

  test('the input enforces with the same constant', () {
    expect(_count('maxLength: kTextMessageMax'), 1);
  });

  test('both receive points enforce through one function', () {
    // Definition + host receive + controller receive.
    expect(_count('truncateTextMessage('), 3);
    expect(_count('chars.take(kTextMessageMax)'), 1);
  });

  test('no second numeric cap hides in the text path', () {
    // A literal 500 anywhere else in session_pages
    // would be a second cap (the constant's own line
    // and its doc comment aside, the timer/ports use
    // other numbers).
    final src = File('lib/session_pages.dart').readAsStringSync();
    final capLines = src
        .split('\n')
        .where((l) => l.contains('500') && !l.contains('kTextMessageMax'))
        .where((l) => l.contains('maxLength') || l.contains('take('))
        .length;
    expect(capLines, 0);
  });
}
