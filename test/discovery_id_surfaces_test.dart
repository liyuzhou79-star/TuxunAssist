// v0.6.230 third-order cross-surface pass #23: the
// discovery identity (port 47810 + NSD service type)
// is single-sourced per language. On the Dart side
// ONE constant (sessionPort) feeds the bind, both
// connects, the reconnect, the QR payload's port and
// the scan-report flow — no second 47810 literal
// exists, so the advertised port is the listened port
// by construction. Kotlin necessarily carries twin
// literals (no shared source with Dart): exactly one
// each, censused here, so a one-sided change — whose
// symptom is precisely 'devices cannot see each
// other' — trips the ledger.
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
  test('one Dart port constant, no stray literal', () {
    expect(_count('const int sessionPort = 47810;'), 1);
    expect(_count('47810'), 1);
  });

  test('every Dart consumer reads the constant', () {
    // 13 occurrences on 11 lines: definition + doc
    // reference + bind/connect/reconnect/payload and
    // the scan-report flow's parameter + uses.
    expect(_count('sessionPort'), 13);
    expect(_count("'port': sessionPort"), 1);
  });

  test('the Kotlin twins are single each', () {
    final kt = File(
            'android/app/src/main/kotlin/com/tuxunassist/android/MainActivity.kt')
        .readAsStringSync();
    expect('SESSION_PORT = 47810'.allMatches(kt).length, 1);
    expect('"_tuxunassist._tcp."'.allMatches(kt).length, 1);
    expect('47810'.allMatches(kt).length, 1);
  });

  test('the service type never leaks into Dart', () {
    expect(_count('_tuxunassist._tcp'), 0);
  });
}
