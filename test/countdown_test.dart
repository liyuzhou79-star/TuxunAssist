import 'package:flutter_test/flutter_test.dart';
import 'package:tuxunassist/countdown_ring.dart';

void main() {
  group('bigCodeExpired (v0.6.99)', () {
    test('no expiry never expires', () {
      expect(bigCodeExpired(null, 0), isFalse);
      expect(bigCodeExpired(null, 9999999999), isFalse);
    });

    test('before the expiry second the code is alive', () {
      expect(bigCodeExpired(1000, 999), isFalse);
    });

    test('at the expiry second the display counts it dead', () {
      // Same conservative display rule as the hosting cards: the
      // dialog stops handing the code out from the expiry second on.
      expect(bigCodeExpired(1000, 1000), isTrue);
    });

    test('after the expiry second it stays dead', () {
      expect(bigCodeExpired(1000, 1001), isTrue);
    });
  });

  group('pairingExpiryFlipApplies (v0.6.142)', () {
    test('flip lands while its expiry is still the current one', () {
      expect(pairingExpiryFlipApplies(1300, 1300), isTrue);
    });

    test('a replaced pairing blocks the stale flip', () {
      // Regeneration installs a later expiry; the old countdown's
      // crossing tick must not mark the new code expired.
      expect(pairingExpiryFlipApplies(1300, 1600), isFalse);
    });

    test('no current pairing blocks the flip', () {
      expect(pairingExpiryFlipApplies(1300, null), isFalse);
    });

    test('same-second regeneration keeps the flip valid', () {
      // The new pairing genuinely expires at the same second, so
      // a flip at that second is correct for it too.
      expect(pairingExpiryFlipApplies(1300, 1300), isTrue);
    });
  });
}
