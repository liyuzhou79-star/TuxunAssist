import 'package:flutter_test/flutter_test.dart';
import 'package:tuxunassist/app_lock.dart';

/// App lock primitives (v0.6.207): the stored form never
/// contains the PIN, verification is exact and total, and
/// the relock grace boundary is pinned.
void main() {
  group('pin storage', () {
    test('the stored string never contains the PIN', () {
      final stored = pinHash('135790', newPinSalt());
      expect(stored.contains('135790'), isFalse);
      expect(stored.split(':').length, 2);
    });

    test('the same PIN under different salts stores differently', () {
      expect(
          pinHash('0000', newPinSalt()), isNot(pinHash('0000', newPinSalt())));
    });

    test('salts are 32 lowercase hex chars and vary', () {
      final a = newPinSalt();
      final b = newPinSalt();
      expect(a.length, 32);
      expect(RegExp(r'^[0-9a-f]+$').hasMatch(a), isTrue);
      expect(a, isNot(b));
    });
  });

  group('verifyPin', () {
    test('the right PIN verifies, wrong ones do not', () {
      final stored = pinHash('2468', newPinSalt());
      expect(verifyPin('2468', stored), isTrue);
      expect(verifyPin('2469', stored), isFalse);
      expect(verifyPin('246', stored), isFalse);
      expect(verifyPin('24680', stored), isFalse);
    });

    test('malformed stores verify as false, never throw', () {
      expect(verifyPin('2468', null), isFalse);
      expect(verifyPin('2468', ''), isFalse);
      expect(verifyPin('2468', 'nocolon'), isFalse);
      expect(verifyPin('2468', ':hashonly'), isFalse);
      expect(verifyPin('2468', 'saltonly:'), isFalse);
      expect(verifyPin('', pinHash('2468', newPinSalt())), isFalse);
    });

    test('a tampered hash does not verify', () {
      final stored = pinHash('1357', newPinSalt());
      final tampered =
          '${stored.substring(0, stored.length - 1)}${stored.endsWith('0') ? '1' : '0'}';
      expect(verifyPin('1357', tampered), isFalse);
    });
  });

  group('shouldRelock', () {
    test('unarmed locks never engage', () {
      expect(shouldRelock(awaySeconds: null, enabled: false, hasPin: true),
          isFalse);
      expect(shouldRelock(awaySeconds: null, enabled: true, hasPin: false),
          isFalse);
      expect(shouldRelock(awaySeconds: 9999, enabled: false, hasPin: false),
          isFalse);
    });

    test('a cold start always locks when armed', () {
      expect(
          shouldRelock(awaySeconds: null, enabled: true, hasPin: true), isTrue);
    });

    test('the grace boundary is thirty seconds', () {
      expect(
          shouldRelock(awaySeconds: 29, enabled: true, hasPin: true), isFalse);
      expect(
          shouldRelock(awaySeconds: 30, enabled: true, hasPin: true), isFalse);
      expect(
          shouldRelock(awaySeconds: 31, enabled: true, hasPin: true), isTrue);
    });
  });
}
