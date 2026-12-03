// v0.6.308 third-order cross-surface pass #101: countdown ring and
// countdown wording — one ring (1 definition, 1 call inside
// PairingCountdown), one countdown widget (1 definition, 2 calls), the
// short '还剩 N 秒' line shared by the two big dialogs, and the expired
// sentence in five places (two dialogs, one verify result, two hosting
// cards). Two expiry guards, one definition and two calls each.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _ringFile() => File('lib/countdown_ring.dart').readAsStringSync();

int _count(String region, String needle) =>
    needle.allMatches(region).length;

void main() {
  test('ring: one definition, one call, 38dp, 600ms, 30s red line', () {
    final ring = _ringFile();
    expect(_count(ring, 'class CountdownRing extends'), 1);
    expect(_count(ring, 'CountdownRing('), 2);
    expect(_count(ring, 'CountdownRing(secondsLeft: left, totalSeconds: 300)'),
        1);
    expect(_count(ring, 'width: 38,'), 1);
    expect(_count(ring, 'height: 38,'), 1);
    expect(_count(ring, 'duration: motionDuration(context, 600)'), 1);
    expect(_count(ring, 'secondsLeft <= 30 ? scheme.error : scheme.primary'),
        1);
    expect(_count(ring, "'\$secondsLeft',"), 1);
  });

  test('countdown widget: one definition, two calls, one buzz at crossing',
      () {
    final ring = _ringFile();
    expect(_count(ring, 'class PairingCountdown extends'), 1);
    expect(_count(ring, 'PairingCountdown('), 1);
    final main = File('lib/main.dart').readAsStringSync();
    final pages = File('lib/session_pages.dart').readAsStringSync();
    expect(_count(main, 'PairingCountdown('), 1);
    expect(_count(pages, 'PairingCountdown('), 1);
    expect(_count(ring, "Text('还剩 \$left 秒，只能用一次。')"), 1);
    expect(_count(ring, 'Timer.periodic(const Duration(seconds: 1)'), 2);
    expect(_count(ring, 'HapticFeedback.mediumImpact()'), 1);
    expect(_count(ring, '_timer?.cancel()'), 4);
  });

  test('countdown texts: short line twice, expired sentence five times',
      () {
    final ring = _ringFile();
    final main = File('lib/main.dart').readAsStringSync();
    final pages = File('lib/session_pages.dart').readAsStringSync();
    expect(_count(ring, "'还剩 \$_left 秒'"), 1);
    expect(_count(pages, "'还剩 \$_left 秒'"), 1);
    final all = ring + main + pages;
    expect(_count(all, "'配对码已失效，请重新生成。'"), 5);
    expect(_count(main, "'expired' => '配对码已失效，请重新生成。'"), 1);
    expect(_count(main, "const Text('配对码已失效，请重新生成。')"), 1);
    expect(_count(pages, "const Text('配对码已失效，请重新生成。')"), 1);
  });

  test('expiry guards: one definition and two calls each', () {
    final ring = _ringFile();
    final main = File('lib/main.dart').readAsStringSync();
    final pages = File('lib/session_pages.dart').readAsStringSync();
    expect(_count(ring, 'bool bigCodeExpired('), 1);
    expect(_count(ring, 'bigCodeExpired(widget.expiresAtUnix, _nowUnix)'), 1);
    expect(_count(pages, 'bigCodeExpired(_expiresAt, _nowUnix)'), 1);
    expect(_count(ring, 'bool pairingExpiryFlipApplies('), 1);
    expect(_count(main, 'pairingExpiryFlipApplies('), 1);
    expect(_count(pages, 'pairingExpiryFlipApplies('), 1);
    final lan = File('lib/lan_session.dart').readAsStringSync();
    expect(_count(lan, '正在重连…（还剩'), 1);
  });
}
