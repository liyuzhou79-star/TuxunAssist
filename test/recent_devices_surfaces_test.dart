// v0.6.223 third-order cross-surface pass #16: recent
// devices live in ONE store (RecentDevices) behind one
// API — every read is a load(), every mutation
// (record / remove / setAlias / clear / saveAll for
// undo) has exactly one call site, and all mutations
// serialize through the store's chain. The cap (8) is
// one constant applied at upsert and at save; dedupe
// by host lives only in upsert; the display name is
// one getter (alias wins) used by the list and the
// delete snackbar alike. All faces are on the join
// page — the home page has no recent list.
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
  test('one store: reads and mutations each have one door', () {
    expect(_count('RecentDevices.load()'), 4);
    expect(_count('RecentDevices.record('), 1);
    expect(_count('RecentDevices.remove('), 1);
    expect(_count('RecentDevices.setAlias('), 1);
    expect(_count('RecentDevices.clear()'), 1);
    expect(_count('RecentDevices.saveAll('), 1);
  });

  test('cap and dedupe are written once each', () {
    expect(_count('static const int maxEntries = 8;'), 1);
    // Applied at upsert and at whole-list save.
    expect(_count('.take(maxEntries)'), 2);
    // Dedupe by host exists only inside upsert.
    expect(_count('d.host != device.host'), 1);
  });

  test('one display-name resolution', () {
    expect(_count('String get displayName'), 1);
    // Getter definition site aside, its uses: list row,
    // delete snackbar, and the rename affordance.
    expect(_count('.displayName'), 3);
  });

  test('the store key is a single literal', () {
    expect(_count("'recent_devices'"), 1);
  });
}
