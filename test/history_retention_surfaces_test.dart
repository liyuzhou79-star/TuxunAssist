// v0.6.224 third-order cross-surface pass #17: session
// history retention is one rule in one store — a
// per-direction cap of 20 applied by the single
// capPerRole function on both the add path and the
// whole-list save path. Every surface reads through
// SessionHistory.load(); the home latest-session card
// derives from that same load via latestRecord (no
// separately kept 'last session' copy); clearing is
// per-direction through clearRole, and undo restores
// through saveAll, which re-applies the same cap.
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
  test('one cap constant, one capping function', () {
    expect(_count('static const int maxEntries = 20;'), 1);
    // Definition + add path + save path.
    expect(_count('capPerRole('), 3);
  });

  test('all reads go through the one load door', () {
    expect(_count('SessionHistory.load()'), 9);
    // The only two writers (pinned in pass #8).
    expect(_count('SessionHistory.add('), 2);
  });

  test('clear and undo use the same store doors', () {
    // One clear call per direction (host / controller).
    expect(_count('SessionHistory.clearRole('), 2);
    expect(_count('SessionHistory.saveAll('), 2);
  });

  test('the home latest card derives, never stores', () {
    // Definition + the home page's single derivation.
    expect(_count('latestRecord('), 2);
  });
}
