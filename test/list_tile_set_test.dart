// v0.6.197 list-tile set pass: a row's TRAILING form
// is its tap semantics in this app. A chevron means
// "tapping does something" — the seven navigation rows
// (home group x4, settings injection tier, the
// latest-session card whose leading is a CircleAvatar
// because the row carries a peer identity, and the
// permissions _specialRow builder whose tap leaves for
// the system settings) plus the one action row (copy
// diagnostics: it copies and stays, but the chevron
// still promises an action — dropping it would make a
// tappable row indistinguishable from a display row).
// A status text or a grant button in the trailing slot
// means the row itself is not the tap target (the
// Shizuku / Root rows: no leading, no onTap — the card
// header carries the icon). The picked-mark switcher
// means "tap selects" (discovered / recent device
// rows). No trailing at all means display only (the
// About licence row and the two history-row twins,
// whose gesture lives on their Dismissible wrapper and
// whose contentPadding is zero inside the padded card).
// This ledger pins the census so a new row with the
// wrong trailing form fails here first.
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
  test('raw list tiles are fifteen, beside the two toggle forms', () {
    expect(_count('ListTile('), 18);
    expect(_count('SwitchListTile('), 2);
    expect(_count('CheckboxListTile('), 1);
    expect(
      _count('ListTile(') -
          _count('SwitchListTile(') -
          _count('CheckboxListTile('),
      15,
    );
  });

  test('chevrons are the eight tile arrows plus the hero arrow', () {
    expect(_count('Icons.chevron_right'), 9);
  });

  test('the twin rows keep their leading icons', () {
    // Pick rows: discovered + recent devices. The third
    // phone glyph is the scan-report visitor row's icon
    // (v0.6.204 — a plain Row, not a tile).
    expect(_count('Icons.phone_android'), 3);
    // Display rows: host + guest history.
    expect(_count('Icons.person_outline'), 2);
  });

  test('zero content padding exists only on the history twins', () {
    expect(_count('contentPadding: EdgeInsets.zero'), 2);
  });
}
