// v0.6.214 third-order cross-surface pass #7: this phone's
// own LAN address is one fact with one source —
// NativeBridge.localIp() — and every surface that states
// it must state the same value: the pairing QR payload,
// the card caption, the share tail, the broadcast line,
// the scan-report URL and the report server's BIND
// address (read through the same field, so what is shown
// is what is bound). The host page re-reads it on its 2 s
// poll, so a Wi-Fi switch re-presents everywhere at once.
// The join page's own address has exactly one job —
// completing a typed tail number against the own subnet —
// and is never displayed or sent, so it can never be
// mistaken for the peer's address.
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
  test('one source, five readers', () {
    // Host setup, host 2 s poll, join init, join 2 s poll,
    // diagnostics at tap. A sixth reader would be a second
    // cache of the same fact.
    expect(_count('NativeBridge.localIp()'), 5);
  });

  test('host surfaces and the bind all read the one field', () {
    expect(_count("'ip': _ip ?? ''"), 1); // pairing QR payload
    expect(_count('或扫码连接（'), 1); // card caption
    expect(_count('buildReportUrl(_ip!'), 1); // report QR link
    // The report server binds through the same field.
    expect(_count('hostIp: () => _ip'), 1);
  });

  test('diagnostics names it once, read fresh at tap', () {
    expect(_count('局域网地址：'), 1);
  });

  test('join-side own address only completes tail numbers', () {
    // Declaration, init write, poll compare, poll write,
    // and the two completeTailAddress reads — no display,
    // no send site among them.
    expect(_count('_ownIp'), 6);
    expect(_count('completeTailAddress(_ipInput.text, _ownIp)'), 2);
  });
}
