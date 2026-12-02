// v0.6.245 third-order cross-surface pass #38: the
// heartbeat is a symmetric two-message protocol —
// EACH page pings, EACH page answers a ping with a
// pong, EACH page swallows pongs. Exactly one
// construction and one branch per message per
// page: two of everything across lib, no third
// path can fabricate a pong (liveness can only be
// proven by the peer's real reply, never by a
// local timer inventing one).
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
  test('one ping construction per page', () {
    expect(_count("'t': 'ping'"), 2);
  });

  test('one pong construction per page', () {
    expect(_count("'t': 'pong'"), 2);
  });

  test('one ping branch per page', () {
    expect(_count("msg['t'] == 'ping'"), 2);
  });

  test('one pong branch per page', () {
    expect(_count("msg['t'] == 'pong'"), 2);
  });
}
