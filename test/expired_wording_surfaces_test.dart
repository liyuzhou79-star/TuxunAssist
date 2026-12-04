// v0.6.343 third-order cross-surface pass #131: the '过期'
// wording — 5 occurrences. Expired means only the pairing
// code's 5-minute expiry: the time is up, the code is dead.
// It pairs with 锁定 (#132): expiry is time running out,
// locking is five wrong tries. The about bullet is the only
// place stating all three rules together (expiry, single use,
// lock). 过期 and 失效 are a pinned two-word settlement, not
// drift: 过期 on the card labels, the guest-facing reject
// line, and the rule bullet; 失效 on the host's own expired
// sentences (countdown ring, both big dialogs, demo switch) —
// pinned by earlier passes and re-verified here, not changed.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n');

int _count(String region, String needle) =>
    needle.allMatches(region).length;

void main() {
  test('total: 5 过期 across the library', () {
    expect(_count(_lib(), '过期'), 5);
  });

  test('verify switch: expired branch once, 失效 is its own settlement', () {
    final src = _lib();
    expect(_count(src, '配对码已过期，请对方重新生成。'), 1);
    // Host-side expired sentence, pinned by earlier passes ×5:
    // countdown ring, session countdown line, two big dialogs,
    // demo verify switch. Guest hears 过期, host tells itself 失效.
    expect(_count(src, '配对码已失效，请重新生成。'), 5);
    // Wrong code is 失效 too — but a different branch, not expiry.
    expect(_count(src, '配对码不对或已失效。'), 1);
    expect(_count(src, '失效'), 6);
    // The locked sibling ends the same way, different reason.
    expect(_count(src, '对方配对码已锁定，请对方重新生成。'), 1);
  });

  test('card faces: the same ternary on both pairing cards', () {
    final src = _lib();
    expect(_count(src, "expired ? '已过期'"), 2);
    expect(_count(src, "?? '------'"), 2);
  });

  test('about bullet and dimming comment: once each', () {
    final src = _lib();
    expect(
      _count(src, '• 配对码 5 分钟过期、只能用一次、输错 5 次锁定。'),
      1,
    );
    expect(_count(src, "card's own 已过期 line."), 1);
  });
}
