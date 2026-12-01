// v0.6.208 third-order cross-surface pass #1: the
// device name is ONE fact with ONE resolution rule —
// custom name if set, else the system name
// (AppSettings.effectiveDeviceName, single
// definition). Every surface that introduces this
// device to anyone — the host's accept name, the
// controller's hello and resume-hello names, the
// settings diagnostics line — must resolve through
// it. The two remaining raw system-name reads feed
// the settings editor's own "system name" slot,
// which by role shows the RAW system name (it is the
// custom name's fallback hint), in the load +
// resume pair. The NSD registration name follows
// the same rule natively (audited in the v0.6.208
// INTERACTION.md card; Kotlin is outside this
// test's lib/ census).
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
  test('one definition, four resolution call sites', () {
    // 1 definition + 4 calls (host accept, controller
    // hello, controller resume, diagnostics).
    expect(_count('effectiveDeviceName('), 5);
    expect(_count('AppSettings.effectiveDeviceName('), 4);
  });

  test('raw system-name reads are the tabled six', () {
    // 4 feed the resolution above; 2 feed the
    // settings editor's system-name slot (load +
    // resume re-read pair).
    expect(_count('NativeBridge.deviceName()'), 6);
  });
}
