// v0.6.259 third-order cross-surface pass #52:
// recent devices delete by their natural key —
// the host string — the deliberate contrast with
// records' full-field identity (#51). The SAME
// host comparison keys the upsert dedupe and the
// alias targeting; the page's delete goes through
// the one remove() entry onto the serial queue
// (#17) and the pure without(). The two stores
// (recent devices / session history) live under
// separate single-defined keys, so a device delete
// can never touch records.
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
  test('the host key comparison serves dedupe and alias', () {
    expect(_count('d.host == host'), 2);
  });

  test('one without for devices', () {
    final src = File('lib/history.dart').readAsStringSync();
    expect(
        'static List<RecentDevice> without(List<RecentDevice> list, String host)'
            .allMatches(src)
            .length,
        1);
  });

  test('one page delete entry', () {
    expect(_count('RecentDevices.remove('), 1);
  });

  test('the two stores live under separate keys', () {
    expect(_count("'recent_devices'"), 1);
    expect(_count("'session_history'"), 1);
  });

}
