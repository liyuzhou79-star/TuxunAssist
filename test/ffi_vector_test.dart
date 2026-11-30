import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';

String hex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

List<int> unhex(String s) => List<int>.generate(
    s.length ~/ 2, (i) => int.parse(s.substring(2 * i, 2 * i + 2), radix: 16));

/// Cross-implementation vectors (v0.6.117): the Rust core and the
/// Dart fallback (the `cryptography` package) must produce byte-
/// identical results from the same inputs, or a phone on the Rust
/// path could not hold a session with one on the fallback. The
/// Rust unit tests in rust/src/lib.rs assert the same vectors;
/// if either side's layout drifts, its own suite goes red.
void main() {
  group('cross-implementation vectors (Rust core vs Dart fallback)', () {
    final secretA = Uint8List.fromList(List<int>.generate(32, (i) => i));
    final secretB = Uint8List.fromList(List<int>.generate(32, (i) => 32 + i));

    test('X25519 public keys and SHA-256 session key match', () async {
      final alg = X25519();
      final pairA = await alg.newKeyPairFromSeed(secretA);
      final pairB = await alg.newKeyPairFromSeed(secretB);
      final pubA = await pairA.extractPublicKey();
      final pubB = await pairB.extractPublicKey();
      expect(hex(pubA.bytes),
          '8f40c5adb68f25624ae5b214ea767a6ec94d829d3d7b5e1ad1ba6f3e2138285f');
      expect(hex(pubB.bytes),
          '358072d6365880d1aeea329adf9121383851ed21a28e3b75e965d0d2cd166254');
      final shared = await alg.sharedSecretKey(
        keyPair: pairA,
        remotePublicKey: pubB,
      );
      final key = sha256.convert(await shared.extractBytes()).bytes;
      expect(hex(key),
          '07bbf3ff34d8faadd6d84c29f28056d14183996e90fdacf92e4a901ea6404aa6');
    });

    test('ChaCha20-Poly1305 wire bytes match (ciphertext || tag)',
        () async {
      final key = unhex(
          '07bbf3ff34d8faadd6d84c29f28056d14183996e90fdacf92e4a901ea6404aa6');
      final nonce = unhex('a0a1a2a3a4a5a6a7a8a9aaab');
      final plain = 'tap:100,200'.codeUnits;
      final box = await Chacha20.poly1305Aead().encrypt(
        plain,
        secretKey: SecretKey(key),
        nonce: nonce,
      );
      final wire = <int>[...box.cipherText, ...box.mac.bytes];
      expect(hex(wire), '03f3dba8eb6347bc082e4e1cfe2cf5ece5d48b38a7966b9cd4307f');
      // And the pinned wire bytes decrypt back under the fallback.
      final opened = await Chacha20.poly1305Aead().decrypt(
        SecretBox(wire.sublist(0, wire.length - 16),
            nonce: nonce, mac: Mac(wire.sublist(wire.length - 16))),
        secretKey: SecretKey(key),
      );
      expect(opened, plain);
    });
  });
}
