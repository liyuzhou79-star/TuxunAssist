// v0.6.256 third-order cross-surface pass #49: the
// record's hiddenAppAlerts count comes from ONE
// live counter on the host page. The counter is
// incremented at exactly one point (the alert
// fire's rising edge, #30) and read at exactly one
// point (the host record build) — a snapshot, per
// #27. The field serializes ONLY when positive
// (zero leaves no key; legacy records decode as
// 0), and the guest record build never passes the
// field at all: guest records are structurally
// always zero, the list being a host-side fact.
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
  test('the counter increments at one point only', () {
    expect(_count('_hiddenAppAlerts += 1'), 1);
  });

  test('the counter is read at the host record build only', () {
    expect(_count('hiddenAppAlerts: _hiddenAppAlerts'), 1);
  });

  test('the field serializes only when positive', () {
    expect(_count("if (hiddenAppAlerts > 0) 'alerts': hiddenAppAlerts"), 1);
  });

  test('the decode is total', () {
    expect(
        _count('hiddenAppAlerts: alerts is num ? alerts.toInt() : 0'), 1);
  });
}
