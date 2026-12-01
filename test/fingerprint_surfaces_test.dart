// v0.6.212 third-order cross-surface pass #5: the session
// key fingerprint is ONE fact (SessionCrypto.fingerprint —
// SHA-256 of the derived key, first 8 hex chars, uppercase,
// no grouping) presented for out-loud comparison. Both live
// session pages must show the identical string in the
// identical check line; the controller's standing status
// line carries the same value; a reconnect re-presents the
// SAME fingerprint (the resume frame sends the page's own
// value back and the host's ResumeGuard admits on exactly
// it, the resumed page reading the first leg's crypto); and
// the fingerprint must never leak into anything that
// persists — history records carry no such field and the
// diagnostics snapshot never includes it.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n');

String _file(String name) => File('lib/$name').readAsStringSync();

int _count(String needle) => needle.allMatches(_lib()).length;

void main() {
  test('the verbal-check line is a verbatim twin on both sides', () {
    expect(
        _count('密钥指纹：\${widget.fingerprint}（与对方一致才对）'),
        2);
  });

  test('controller status line carries the same fingerprint once', () {
    expect(_count('指纹 \${widget.fingerprint}'), 1);
    // Every 密钥指纹： label app-wide: the twin above (2) plus
    // the pairing demo page's self-test line (1), which shows
    // testKeyFingerprint(), NOT a live session key — same
    // label, different fact, recorded in the design card.
    expect(_count('密钥指纹：'), 3);
  });

  test('the fingerprint format is shaped at exactly one point', () {
    // SessionCrypto.fingerprint's substring(0, 8); the demo
    // self-test's substring(0, 32) is a different value and
    // must stay the only other substring shaping.
    expect(_count('substring(0, 8)'), 1);
    expect(_count('.toUpperCase()'), 1);
  });

  test('the fingerprint never persists', () {
    // History records have no fingerprint field at all.
    expect(_file('history.dart').contains('fingerprint'), isFalse);
    // Diagnostics (settings page) never includes one; the
    // only 'fingerprint' hits there are the app lock's
    // biometric wording.
    expect(_file('settings_page.dart').contains('widget.fingerprint'),
        isFalse);
    expect(_file('settings_page.dart').contains('\${_fingerprint'),
        isFalse);
  });

  test('resume re-presents the same fingerprint', () {
    // Controller sends its own page value back verbatim...
    expect(_count("'fp': widget.fingerprint"), 1);
    // ...the host admits on exactly that string...
    expect(_count("guard.accept(msgString(msg, 'fp')"), 1);
    // ...and the pages are built from the first leg's key:
    // host fresh page + controller page + the ResumeGuard
    // armed with the same value (3), host resume page (1).
    expect(_count('fingerprint: crypto.fingerprint'), 3);
    expect(_count('fingerprint: resumeCrypto.fingerprint'), 1);
  });
}
