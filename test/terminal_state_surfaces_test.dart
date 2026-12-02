// v0.6.261 third-order cross-surface pass #54: the
// discovery/broadcast terminal state 'failedFinal'
// is produced natively and only READ in Dart, as a
// string from the bridge map. All six Dart code
// reads compare the same literal — four in the
// pure text/ruling functions (discovery status,
// empty-list text, broadcast text case,
// self-hosting ruling) and two inline in the NSD
// status card — and both presentations agree it is
// final ('已停止重试'), never retryable. No Dart
// code assigns the state: the presentation layer
// cannot declare the terminal state itself.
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
  test('five equality reads of the terminal value', () {
    expect(_count("== 'failedFinal'"), 5);
  });

  test('one switch case for it', () {
    expect(_count("case 'failedFinal':"), 1);
  });

  test('both card lines give the same final wording', () {
    // The bare wording appears a third time in a doc
    // comment quoting the card; the two ternary code
    // sites are the presentations.
    expect(_count("? '失败，已停止重试'"), 2);
  });

  test('the literal census is fully accounted', () {
    // Six code reads + three doc mentions in
    // lan_session.dart. Any new use of the literal —
    // including an assignment, which Dart has none
    // of today (the state arrives via the bridge
    // map) — changes this count and forces a look.
    expect(_count("'failedFinal'"), 9);
  });
}
