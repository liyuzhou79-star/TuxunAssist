import 'package:flutter_test/flutter_test.dart';
import 'package:tuxunassist/lan_session.dart';
import 'package:tuxunassist/security_core.dart';

/// Shared pairing transition cases (v0.6.140): the SAME case set
/// as the `shared_t01`–`shared_t10` tests in rust/src/lib.rs,
/// case IDs identical. The pairing state machine exists twice —
/// the Rust crate's PairingSession is authoritative, HostPairing
/// here enforces the same rules live (the FFI surface exposes no
/// verify state) — and the two must transition identically; this
/// is the state-machine twin of the v0.6.117 cross-implementation
/// vectors. Canonical setup: code '123456' created at t=1000,
/// expires at 1300; wrong input '000000'. Result mapping: Rust
/// Ok/WrongCode/Expired/Locked/AlreadyUsed <-> 'ok'/'wrong'/
/// 'expired'/'locked'/'used'. HostPairing takes (code,
/// expiresAtUnix) directly, where the Rust side builds the same
/// state with with_code(code, 1000). Every case also pins the
/// end state (attempts / locked / used).
void main() {
  group('shared pairing transitions (Rust PairingSession twin)', () {
    HostPairing fresh() => HostPairing('123456', 1300);

    test('T01 correct code consumed exactly once', () {
      final hp = fresh();
      expect(hp.verify('123456', 1010), 'ok');
      expect(hp.verify('123456', 1011), 'used');
      expect(hp.attempts, 0);
      expect(hp.locked, isFalse);
      expect(hp.used, isTrue);
    });

    test('T02 wrong tries do not block a later correct', () {
      final hp = fresh();
      expect(hp.verify('000000', 1010), 'wrong');
      expect(hp.verify('000000', 1011), 'wrong');
      expect(hp.verify('123456', 1012), 'ok');
      expect(hp.attempts, 2);
      expect(hp.locked, isFalse);
      expect(hp.used, isTrue);
    });

    test('T03 four wrong then correct still opens', () {
      final hp = fresh();
      for (var i = 0; i < 4; i++) {
        expect(hp.verify('000000', 1010), 'wrong');
      }
      expect(hp.verify('123456', 1011), 'ok');
      expect(hp.attempts, 4);
      expect(hp.locked, isFalse);
      expect(hp.used, isTrue);
    });

    test('T04 fifth wrong locks and reports locked', () {
      final hp = fresh();
      for (var i = 0; i < 4; i++) {
        expect(hp.verify('000000', 1010), 'wrong');
      }
      expect(hp.verify('000000', 1014), 'locked');
      expect(hp.attempts, 5);
      expect(hp.locked, isTrue);
      expect(hp.used, isFalse);
    });

    test('T05 after lock everything is locked', () {
      final hp = fresh();
      for (var i = 0; i < 5; i++) {
        hp.verify('000000', 1010);
      }
      expect(hp.verify('123456', 1015), 'locked');
      expect(hp.verify('000000', 1016), 'locked');
      // The lock check precedes expiry: still locked past it.
      expect(hp.verify('123456', 1301), 'locked');
      expect(hp.attempts, 5);
      expect(hp.locked, isTrue);
      expect(hp.used, isFalse);
    });

    test('T06 expiry second itself still valid', () {
      final hp = fresh();
      expect(hp.verify('123456', 1300), 'ok');
      expect(hp.used, isTrue);
    });

    test('T07 past expiry everything expired and uncounted', () {
      final hp = fresh();
      expect(hp.verify('000000', 1301), 'expired');
      expect(hp.verify('123456', 1302), 'expired');
      expect(hp.attempts, 0);
      expect(hp.locked, isFalse);
      expect(hp.used, isFalse);
    });

    test('T08 wrong at boundary counts, past expiry does not', () {
      final hp = fresh();
      expect(hp.verify('000000', 1300), 'wrong');
      expect(hp.verify('000000', 1301), 'expired');
      expect(hp.verify('123456', 1301), 'expired');
      expect(hp.attempts, 1);
      expect(hp.locked, isFalse);
      expect(hp.used, isFalse);
    });

    test('T09 after use wrong is used, never counted', () {
      final hp = fresh();
      expect(hp.verify('123456', 1010), 'ok');
      for (var i = 0; i < 6; i++) {
        expect(hp.verify('000000', 1011 + i), 'used');
      }
      // Expiry precedes used: past the deadline the answer flips.
      expect(hp.verify('123456', 1301), 'expired');
      expect(hp.attempts, 0);
      expect(hp.locked, isFalse);
      expect(hp.used, isTrue);
    });

    test('T10 generation contract', () {
      // Whichever backend generatePairing uses (Rust FFI on a
      // device, the Dart fallback on this host), the contract is
      // the same one the Rust T10 case pins: exactly 6 ASCII
      // digits in [100000, 999999], expiry = generation + 300.
      final before = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final pc = SecurityCore.instance.generatePairing();
      final after = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      expect(pc.code.length, 6);
      expect(pc.code.codeUnits.every((u) => u >= 0x30 && u <= 0x39), isTrue);
      expect(int.parse(pc.code), inInclusiveRange(100000, 999999));
      expect(pc.expiresAtUnix, inInclusiveRange(before + 300, after + 300));
    });
  });
}
