// v0.6.229 third-order cross-surface pass #22: the
// frame channel's 8 MiB cap is checked at ONE point
// (the reader: a negative or over-cap length closes
// the channel — no second reader accepts more), and
// the headroom relationship the 4 MB file cap relies
// on (4 MB -> ~5.5 MiB base64 + JSON/crypto overhead
// < 8 MiB) is stated in exactly ONE place, the file
// cap's comment. Both literals are pinned together:
// changing either number alone breaks the ledger
// before it breaks the math.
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
  test('one length check in the channel reader', () {
    expect(_count('8 * 1024 * 1024'), 1);
    expect(_count('len > 8 * 1024 * 1024'), 1);
  });

  test('the headroom relationship is stated once', () {
    expect(_count('8 MiB'), 1);
    // The file cap it protects (also pinned in #12).
    expect(_count('const int kMaxFileBytes = 4 * 1024 * 1024;'), 1);
  });

  test('no second frame-size literal exists', () {
    // Every MiB-scale product in the channel file is
    // accounted for: the frame check, the file cap,
    // and formatBytes' boundary + division. A fifth
    // would be a second cap or a second relationship.
    final src = File('lib/lan_session.dart').readAsStringSync();
    expect('1024 * 1024'.allMatches(src).length, 4);
  });

  test('the reader closes on violation, never truncates', () {
    // The check is immediately followed by a close in
    // the source — an over-cap frame is a dead channel,
    // not a shortened message.
    final src = File('lib/lan_session.dart').readAsStringSync();
    final at = src.indexOf('len > 8 * 1024 * 1024');
    expect(at, greaterThanOrEqualTo(0));
    expect(src.substring(at, at + 120).contains('_close();'), isTrue);
  });
}
