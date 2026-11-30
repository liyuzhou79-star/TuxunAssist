import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tuxunassist/lan_session.dart';
import 'package:tuxunassist/sensitive_apps.dart';
import 'package:tuxunassist/security_core.dart';

void main() {
  group('HostPairing rules', () {
    test('correct code works exactly once', () {
      final hp = HostPairing('123456', 1000);
      expect(hp.verify('123456', 10), 'ok');
      expect(hp.verify('123456', 11), 'used');
    });

    test('expired code is rejected', () {
      final hp = HostPairing('123456', 100);
      expect(hp.verify('123456', 101), 'expired');
    });

    test('locks after five wrong tries, right code then refused', () {
      final hp = HostPairing('123456', 1000);
      for (var i = 0; i < 4; i++) {
        expect(hp.verify('000000', 10), 'wrong');
      }
      expect(hp.verify('000000', 10), 'locked');
      expect(hp.verify('123456', 10), 'locked');
    });

    test('verify precedence and the boundary second', () {
      // Valid THROUGH the expiry second; expired only
      // after it (v0.6.91 audit: the card's countdown
      // reaches zero in that same second, so the display
      // errs conservative, never the reverse).
      final edge = HostPairing('123456', 100);
      expect(edge.verify('123456', 100), 'ok');
      // Expiry is reported before 'used' for a consumed
      // code past its deadline.
      expect(edge.verify('123456', 101), 'expired');
      // A locked generation stays 'locked' even past
      // expiry — the lock check comes first.
      final locked = HostPairing('123456', 100);
      for (var i = 0; i < 5; i++) {
        locked.verify('000000', 10);
      }
      expect(locked.verify('123456', 101), 'locked');
      // Wrong tries against an expired code do not count
      // toward the lock — expiry returns first.
      final dead = HostPairing('123456', 100);
      expect(dead.verify('000000', 101), 'expired');
      expect(dead.attempts, 0);
    });
  });

  group('ResumeGuard', () {
    test('accepts the same fingerprint inside the window', () {
      final g = ResumeGuard(fingerprint: 'AB12', expiresAtUnix: 1000);
      expect(g.accept('AB12', 999), isTrue);
    });

    test('rejects a different fingerprint and expired windows', () {
      final g = ResumeGuard(fingerprint: 'AB12', expiresAtUnix: 1000);
      expect(g.accept('ZZ99', 10), isFalse);
      expect(g.accept('AB12', 1001), isFalse);
    });

    test('stops after maxResumes', () {
      final g =
          ResumeGuard(fingerprint: 'AB12', expiresAtUnix: 1000, maxResumes: 2);
      expect(g.accept('AB12', 10), isTrue);
      expect(g.accept('AB12', 11), isTrue);
      expect(g.accept('AB12', 12), isFalse);
    });

    test('rejected attempts do not burn the resume budget', () {
      // The counter and the window are one ledger (v0.6.89
      // audit): every failure path — wrong fingerprint,
      // expired window — must return before the increment,
      // so stray or late resumes can never eat the budget
      // a legitimate reconnect still needs.
      final g =
          ResumeGuard(fingerprint: 'AB12', expiresAtUnix: 1000, maxResumes: 2);
      expect(g.accept('ZZ99', 10), isFalse);
      expect(g.accept('AB12', 1001), isFalse);
      expect(g.resumes, 0);
      expect(g.accept('AB12', 10), isTrue);
      expect(g.accept('AB12', 11), isTrue);
      expect(g.accept('AB12', 12), isFalse);
    });

    test('the window boundary second still accepts', () {
      // Rejection is nowUnix > expiresAtUnix, so the exact
      // boundary second is the last one that counts.
      final g = ResumeGuard(fingerprint: 'AB12', expiresAtUnix: 1000);
      expect(g.accept('AB12', 1000), isTrue);
      expect(g.accept('AB12', 1001), isFalse);
    });
  });

  group('SensitiveApps', () {
    test('flags banking and payment packages', () {
      expect(SensitiveApps.isSensitive('com.eg.android.AlipayGphone'), isTrue);
      expect(SensitiveApps.isSensitive('com.icbc'), isTrue);
      expect(SensitiveApps.isSensitive('com.unionpay'), isTrue);
    });

    test('does not flag ordinary apps or null', () {
      expect(SensitiveApps.isSensitive('com.tencent.mm'), isFalse);
      expect(SensitiveApps.isSensitive('com.android.settings'), isFalse);
      expect(SensitiveApps.isSensitive(null), isFalse);
      expect(SensitiveApps.isSensitive(''), isFalse);
    });
  });

  group('SessionCrypto (fallback path on host)', () {
    test('two sides derive the same key and roundtrip a message', () async {
      final a = await SessionCrypto.create();
      final b = await SessionCrypto.create();
      await a.derive(b.publicKey);
      await b.derive(a.publicKey);
      expect(a.hasKey, isTrue);
      expect(b.hasKey, isTrue);
      expect(a.fingerprint, b.fingerprint);

      final plain = Uint8List.fromList('tap:0.5,0.5'.codeUnits);
      final wire = await a.encrypt(plain);
      final clear = await b.decrypt(wire);
      expect(clear, plain);

      final tampered = Uint8List.fromList(wire);
      tampered[tampered.length - 1] ^= 1;
      expect(await b.decrypt(tampered), isNull);
    });
  });

  group('secondsLeft bounds', () {
    test('fresh expiry reads within the last second of the window', () {
      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      expect(HostPairing('123456', now + 300).secondsLeft,
          inInclusiveRange(299, 300));
      expect(PairingCode('123456', now + 300).secondsLeft,
          inInclusiveRange(299, 300));
    });

    test('past expiry reads zero or negative, never positive', () {
      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      expect(HostPairing('123456', now - 5).secondsLeft, lessThanOrEqualTo(0));
      expect(PairingCode('123456', now - 5).secondsLeft, lessThanOrEqualTo(0));
    });
  });
}
