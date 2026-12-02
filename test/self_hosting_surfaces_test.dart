// v0.6.263 third-order cross-surface pass #56: the
// self-hosting ruling (is this discovered host
// actually me?) is ONE pure function with ONE
// consumer — the join page's _selfHosting getter —
// and its input is the very _nsd['hostState']
// value the status card displays (#54), so the
// ruling and the display can never diverge: they
// read the same field of the same bridge map. No
// second place re-derives self-hosting from the
// raw state.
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
  test('one ruling, one consumer', () {
    expect(_count('nsdSelfHosting('), 2);
    expect(_count('bool nsdSelfHosting('), 1);
  });

  test('the consumer is the join page getter', () {
    expect(_count('bool get _selfHosting => nsdSelfHosting('), 1);
  });

  test('the getter feeds the shared bridge value', () {
    expect(
        _count("nsdSelfHosting(_nsd['hostState'])"), 1);
  });
}
