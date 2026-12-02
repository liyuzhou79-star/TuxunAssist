// v0.6.258 third-order cross-surface pass #51:
// records carry no id — the full-field match in
// SessionHistory.without IS the identity. It
// compares exactly the six stored fields (peerName,
// startedUnix, durationSeconds, fps, role,
// hiddenAppAlerts), each exactly once, and drops
// only the FIRST identical record (the dropped
// flag), so one swipe deletes one record even
// among interchangeable duplicates. A future field
// added to the record must join this match — the
// census below is the checklist it has to update.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final src = File('lib/history.dart').readAsStringSync();
  int inHistory(String needle) => needle.allMatches(src).length;

  test('every stored field is compared exactly once', () {
    expect(inHistory('r.peerName == record.peerName'), 1);
    expect(inHistory('r.startedUnix == record.startedUnix'), 1);
    expect(inHistory('r.durationSeconds == record.durationSeconds'), 1);
    expect(inHistory('r.fps == record.fps'), 1);
  });

  test('role and alert count complete the field set', () {
    expect(inHistory('r.role == record.role'), 1);
    expect(inHistory('r.hiddenAppAlerts == record.hiddenAppAlerts'), 1);
  });

  test('only the first identical record drops', () {
    expect(inHistory('var dropped = false;'), 1);
    expect(inHistory('dropped = true;'), 1);
  });

  test('the matcher is a single function', () {
    expect(
        inHistory('static List<SessionRecord> without('), 1);
  });

  test('version identity guard (v0.6.258)', () {
    // Standing guard added after the v0.6.257 incident:
    // that release shipped with a stale 0.6.256
    // identity because its prep bumps were lost and
    // the consistency test cannot catch a both-stale
    // pair. Each version's NEW ledger test pins the
    // intended version literally, so a lost bump
    // fails the targeted run loudly.
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec.contains('version: 0.6.258+287'), isTrue);
    final main = File('lib/main.dart').readAsStringSync();
    expect(main.contains("kAppVersion = '0.6.258'"), isTrue);
  });
}
