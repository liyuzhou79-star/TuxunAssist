// v0.6.213 third-order cross-surface pass #6: the pairing
// code lives in exactly two homes — the host page's real
// code and the demo page's demonstration code — and inside
// each home every surface must read the SAME string at any
// instant: the digit slot, the QR payload, speech, copy,
// share and the big-code dialog. Each home has ONE
// generation point that swaps the displayed code and the
// verified code in a single synchronous body, so no
// surface can show a new code while verification still
// honours the old one. At expiry every surface flips to
// the same dead face with the same sentence. And the code
// itself never persists: no storage key, no history, no
// diagnostics.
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
  test('one generation point per home', () {
    // Definition in security_core.dart + host _regenerate
    // + demo _generate. A third caller would be a third
    // place codes are born.
    expect(_count('generatePairing()'), 3);
  });

  test('digit slots are twins on both pairing cards', () {
    expect(_count("expired ? '已过期'"), 2);
    expect(_count("?? '------'"), 2);
    // The countdown ring is the same widget on both cards
    // (constructor declaration + two call sites).
    expect(_count('PairingCountdown('), 3);
  });

  test('QR payload reads the live code at exactly one point', () {
    expect(_count("'code': _pairing?.code"), 1);
  });

  test('speech, copy and share all read the current code', () {
    // One definition + host card + demo card + big-code
    // dialog call sites.
    expect(_count('speakPairingCode('), 4);
    // The spoken format is shaped once.
    expect(_count('配对码是：'), 1);
    // Copy feedback is the same sentence on both cards and
    // in the big-code dialog.
    expect(_count('配对码已复制。'), 3);
    // Share sentence: host with/without address + demo.
    expect(_count('TuxunAssist 配对码'), 3);
  });

  test('expiry speaks one sentence and the code never persists', () {
    // Host card, demo card, demo verify mapping, big-code
    // dialog, big-QR dialog.
    expect(_count('配对码已失效，请重新生成。'), 5);
    // No storage key can hold a code...
    expect(_file('app_settings.dart').toLowerCase().contains('pairing'),
        isFalse);
    // ...and neither history nor diagnostics mention one.
    expect(_file('history.dart').contains('配对码'), isFalse);
    expect(_file('settings_page.dart').contains('配对码'), isFalse);
  });
}
