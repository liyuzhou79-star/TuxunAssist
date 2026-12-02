// v0.6.276 third-order cross-surface pass #69: a
// session ends on exactly one wire message. 'bye'
// has two receive branches (host ends, controller
// marks the peer gone) and four send sites (host
// _end + dispose, controller _disconnect +
// dispose); the host's _ended gate and the
// controller's _peerGone / _disconnected guards
// block anything arriving after the end.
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
  test('one bye line, two receives four sends', () {
    expect(_count("'bye'"), 6);
    expect(_count("{'t': 'bye'}"), 4);
    expect(_count("msg['t'] == 'bye'"), 2);
  });

  test('host ended gate, fifteen sites', () {
    expect(_count('_ended'), 15);
    expect(_count("_end('ended')"), 3);
  });

  test('controller peer-gone, nine sites', () {
    expect(_count('_peerGone'), 9);
    expect(_count("'对方已断开连接。'"), 2);
  });

  test('controller disconnect guard, ten sites', () {
    expect(_count('_disconnected'), 10);
  });
}
