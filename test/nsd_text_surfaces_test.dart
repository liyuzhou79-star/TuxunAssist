// v0.6.262 third-order cross-surface pass #55: the
// NSD state becomes human words through THREE pure
// functions, each defined once in lan_session.dart
// and called at exactly one surface — the join
// page's discovery status line, the host page's
// broadcast line, and the join page's empty-list
// text. No page re-composes any of those sentences
// inline. The NSD status card's two inline lines
// (#54) are a deliberate second track: raw
// sub-state readouts, a different granularity from
// these summary lines.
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
  test('the discovery status text has one def, one call', () {
    expect(_count('discoveryStatusText('), 2);
    expect(_count('String discoveryStatusText('), 1);
  });

  test('the broadcast text has one def, one call', () {
    expect(_count('hostBroadcastText('), 2);
    expect(_count('String hostBroadcastText('), 1);
  });

  test('the empty-list text has one def, one call', () {
    expect(_count('discoveryEmptyText('), 2);
    expect(_count('String discoveryEmptyText('), 1);
  });

  test('all three live in the pure layer', () {
    final src = File('lib/lan_session.dart').readAsStringSync();
    expect('discoveryStatusText('.allMatches(src).length, 1);
    expect('hostBroadcastText('.allMatches(src).length, 1);
    expect('discoveryEmptyText('.allMatches(src).length, 1);
  });
}
