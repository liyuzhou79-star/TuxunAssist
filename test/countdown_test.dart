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
}
