// v0.6.218 third-order cross-surface pass #11: every
// "seconds left" number on the pairing surfaces is a
// pure function of the ONE expiresAtUnix — the card
// countdown, the big-code dialog and the big-QR dialog
// each compute expires-minus-now from the same handed-
// down value, none keeps its own remaining-seconds
// state. The reconnect countdown in a session is a
// DIFFERENT fact (its own deadline, its own helper and
// phrase) and must never be fed by the pairing expiry.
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
  test('three computations, one input value', () {
    // Card countdown widget.
    expect(_count('widget.expiresAtUnix - DateTime.now()'), 1);
    // Big-code dialog.
    expect(_count('widget.expiresAtUnix! - _nowUnix'), 1);
    // Big-QR dialog.
    expect(_count('(_expiresAt ?? 0) - _nowUnix'), 1);
  });

  test('the reconnect countdown is its own fact', () {
    // One definition + the controller status line call.
    expect(_count('reconnectStatusText('), 2);
    expect(_count('正在重连…（还剩'), 1);
    // Its deadline is a session field, never the pairing
    // expiry: the helper takes plain seconds, and the
    // deadline field exists exactly as declared + set +
    // cleared + read in session_pages.
    expect(_count('DateTime? _reconnectDeadline;'), 1);
  });

  test('no remaining-seconds state is kept anywhere', () {
    // A stored _secondsLeft/_remaining field would be a
    // copy that can go stale; the countdowns recompute.
    expect(_count('int _secondsLeft'), 0);
    expect(_count('int _remainingSeconds'), 0);
  });

  test('the countdown phrase family stays as pinned', () {
    // Full card sentence once; short dialog form twice
    // (big code + big QR) — wording itself pinned in
    // v0.6.213's ledger, restated here as the value's
    // display faces.
    expect(_count('还剩 \$left 秒，只能用一次。'), 1);
    expect(_count("还剩 \$_left 秒'"), 2);
  });
}
