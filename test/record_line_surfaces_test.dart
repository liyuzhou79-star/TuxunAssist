// v0.6.255 third-order cross-surface pass #48: a
// record is rendered as text in three places, each
// with ONE composition suited to its surface — the
// home latest line (latestSessionLine: direction,
// time, duration, optional fps, alerts suffix; its
// only consumer is the home card), the share line
// (inside historyShareText: peer name instead of
// direction, no suffix — the export is for reading
// by name), and the two page list rows (inline
// time + duration + suffix). The shared pieces are
// single-sourced: the fps segment uses the one
// guard + formatFps (#40) everywhere, and the
// hidden-alerts suffix is ONE builder consumed by
// the home line and both list rows.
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
  test('the home latest line has one builder, one consumer', () {
    expect(_count('latestSessionLine('), 2);
    expect(_count('String latestSessionLine(SessionRecord r)'), 1);
  });

  test('the alerts suffix is shared by three surfaces', () {
    // Definition + latestSessionLine + both history
    // list rows.
    expect(_count('sessionAlertsSuffix('), 4);
  });

  test('the suffix wording exists once', () {
    expect(_count('名单应用打开过'), 1);
  });

  test('the suffix reads the one counter field', () {
    expect(_count('r.hiddenAppAlerts > 0'), 1);
  });
}
