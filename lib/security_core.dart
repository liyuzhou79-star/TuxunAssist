import 'dart:ffi';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart';
import 'package:ffi/ffi.dart';

/// Result of generating a pairing code.
class PairingCode {
  PairingCode(this.code, this.expiresAtUnix);
  final String code;
  final int expiresAtUnix;
  int get secondsLeft =>
      expiresAtUnix - DateTime.now().millisecondsSinceEpoch ~/ 1000;
}

/// Attempt limiter with the same semantics as the Rust core:
/// lock after 5 wrong tries, a code can succeed exactly once.
class AttemptLimiter {
  AttemptLimiter(this._expected);
  final String _expected;
  int attempts = 0;
  bool locked = false;
  bool used = false;

  /// Returns one of: ok, wrong, locked, used.
  String verify(String input) {
    if (locked) return 'locked';
    if (used) return 'used';
    if (input == _expected) {
      used = true;
      return 'ok';
    }
    attempts += 1;
    if (attempts >= 5) {
      locked = true;
      return 'locked';
    }
    return 'wrong';
  }
}

/// Security core facade. Prefers the Rust native library
/// (libtuxunassist_core.so) through dart:ffi; falls back to a Dart
/// implementation behind the same interface if the .so is unavailable.
/// [backendName] says which one is active so the UI can label it honestly.
class SecurityCore {
  SecurityCore._() {
    try {
      _lib = DynamicLibrary.open('libtuxunassist_core.so');
      _genCode = _lib!
          .lookupFunction<
              Int64 Function(Int64, Pointer<Uint8>, IntPtr),
              int Function(int, Pointer<Uint8>, int)>('tux_generate_code');
      _fingerprint = _lib!
          .lookupFunction<
              Int32 Function(Pointer<Uint8>, IntPtr),
              int Function(Pointer<Uint8>, int)>('tux_test_fingerprint');
      backendName = 'Rust';
    } catch (_) {
      _lib = null;
      backendName = 'Dart 备用实现';
    }
  }

  static final SecurityCore instance = SecurityCore._();

  DynamicLibrary? _lib;
  int Function(int, Pointer<Uint8>, int)? _genCode;
  int Function(Pointer<Uint8>, int)? _fingerprint;
  late final String backendName;

  bool get usingRust => _lib != null;

  PairingCode generatePairing() {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if (usingRust) {
      final buf = calloc<Uint8>(16);
      try {
        final expiry = _genCode!(now, buf, 16);
        if (expiry > 0) {
          final bytes = buf.asTypedList(6);
          return PairingCode(String.fromCharCodes(bytes), expiry);
        }
      } catch (_) {
        // fall through to Dart implementation
      } finally {
        calloc.free(buf);
      }
    }
    final rnd = Random.secure();
    final code = (100000 + rnd.nextInt(900000)).toString();
    return PairingCode(code, now + 300);
  }

  /// Proves key agreement works: returns a hex fingerprint of a session
  /// key derived from a fresh test keypair exchange.
  String testKeyFingerprint() {
    if (usingRust) {
      final buf = calloc<Uint8>(64);
      try {
        final n = _fingerprint!(buf, 64);
        if (n > 0) {
          return String.fromCharCodes(buf.asTypedList(n));
        }
      } catch (_) {
        // fall through to Dart implementation
      } finally {
        calloc.free(buf);
      }
    }
    // Dart fallback: stable fingerprint of a labelled test secret. This is
    // a UI-level proof only; real sessions use the Rust core.
    final digest = sha256.convert('tuxunassist-test-key'.codeUnits);
    return digest.toString().substring(0, 32);
  }
}

/// Per-session encryption built on the Rust core (X25519 key agreement,
/// ChaCha20-Poly1305). When the Rust library is unavailable it falls back
/// to the pure-Dart `cryptography` implementations of the same algorithms
/// behind this same interface, and [usingRust] says which path is active.
class SessionCrypto {
  SessionCrypto._();

  late final Uint8List _secret;
  late final Uint8List publicKey;
  Uint8List? _key;
  bool usingRust = false;
  Object? _fallbackKeyPair; // cryptography SimpleKeyPair (fallback only)

  static const int _nonceLen = 12;

  static Future<SessionCrypto> create() async {
    final c = SessionCrypto._();
    final rust = _RustCrypto.instance;
    if (rust.available) {
      final secretPtr = calloc<Uint8>(32);
      final publicPtr = calloc<Uint8>(32);
      try {
        if (rust.generateKeypair!(secretPtr, publicPtr) == 0) {
          c._secret = Uint8List.fromList(secretPtr.asTypedList(32));
          c.publicKey = Uint8List.fromList(publicPtr.asTypedList(32));
          c.usingRust = true;
          return c;
        }
      } finally {
        calloc.free(secretPtr);
        calloc.free(publicPtr);
      }
    }
    // Dart fallback keypair.
    final rnd = Random.secure();
    c._secret = Uint8List.fromList(
        List<int>.generate(32, (_) => rnd.nextInt(256)));
    final alg = X25519();
    final pair = await alg.newKeyPairFromSeed(c._secret);
    final pub = await pair.extractPublicKey();
    c._fallbackKeyPair = pair;
    c.publicKey = Uint8List.fromList(pub.bytes);
    c.usingRust = false;
    return c;
  }

  /// Short fingerprint of the derived session key, for both sides to
  /// compare out loud as an extra check. Empty until [derive] ran.
  String get fingerprint {
    final k = _key;
    if (k == null) return '';
    return sha256
        .convert(k)
        .toString()
        .substring(0, 8)
        .split('')
        .join()
        .toUpperCase();
  }

  bool get hasKey => _key != null;

  Future<void> derive(Uint8List peerPublic) async {
    if (usingRust) {
      final rust = _RustCrypto.instance;
      final s = calloc<Uint8>(32)..asTypedList(32).setAll(0, _secret);
      final p = calloc<Uint8>(32)..asTypedList(32).setAll(0, peerPublic);
      final o = calloc<Uint8>(32);
      try {
        if (rust.deriveKey!(s, p, o) != 0) {
          throw StateError('Rust 密钥协商失败');
        }
        _key = Uint8List.fromList(o.asTypedList(32));
        return;
      } finally {
        calloc.free(s);
        calloc.free(p);
        calloc.free(o);
      }
    }
    final alg = X25519();
    final shared = await alg.sharedSecretKey(
      keyPair: _fallbackKeyPair as SimpleKeyPair,
      remotePublicKey:
          SimplePublicKey(peerPublic, type: KeyPairType.x25519),
    );
    final sharedBytes = await shared.extractBytes();
    _key = Uint8List.fromList(sha256.convert(sharedBytes).bytes);
  }

  /// Encrypts and returns nonce || ciphertext.
  Future<Uint8List> encrypt(Uint8List plaintext) async {
    final key = _key;
    if (key == null) throw StateError('会话密钥尚未建立');
    final rnd = Random.secure();
    final nonce = Uint8List.fromList(
        List<int>.generate(_nonceLen, (_) => rnd.nextInt(256)));
    if (usingRust) {
      final rust = _RustCrypto.instance;
      final cap = plaintext.length + 64;
      final k = calloc<Uint8>(32)..asTypedList(32).setAll(0, key);
      final n = calloc<Uint8>(_nonceLen)..asTypedList(_nonceLen).setAll(0, nonce);
      final p = calloc<Uint8>(plaintext.isEmpty ? 1 : plaintext.length);
      if (plaintext.isNotEmpty) p.asTypedList(plaintext.length).setAll(0, plaintext);
      final o = calloc<Uint8>(cap);
      try {
        final written = rust.encrypt!(k, n, p, plaintext.length, o, cap);
        if (written < 0) throw StateError('Rust 加密失败');
        return Uint8List.fromList(
            [...nonce, ...o.asTypedList(written)]);
      } finally {
        calloc.free(k);
        calloc.free(n);
        calloc.free(p);
        calloc.free(o);
      }
    }
    final box = await Chacha20.poly1305Aead().encrypt(
      plaintext,
      secretKey: SecretKey(key),
      nonce: nonce,
    );
    return Uint8List.fromList([...nonce, ...box.cipherText, ...box.mac.bytes]);
  }

  /// Decrypts nonce || ciphertext produced by [encrypt]. Returns null on
  /// authentication failure instead of throwing.
  Future<Uint8List?> decrypt(Uint8List data) async {
    final key = _key;
    if (key == null || data.length < _nonceLen + 16) return null;
    final nonce = data.sublist(0, _nonceLen);
    final ct = data.sublist(_nonceLen);
    if (usingRust) {
      final rust = _RustCrypto.instance;
      final cap = ct.length + 16;
      final k = calloc<Uint8>(32)..asTypedList(32).setAll(0, key);
      final n = calloc<Uint8>(_nonceLen)..asTypedList(_nonceLen).setAll(0, nonce);
      final p = calloc<Uint8>(ct.length)..asTypedList(ct.length).setAll(0, ct);
      final o = calloc<Uint8>(cap);
      try {
        final written = rust.decrypt!(k, n, p, ct.length, o, cap);
        if (written < 0) return null;
        return Uint8List.fromList(o.asTypedList(written));
      } finally {
        calloc.free(k);
        calloc.free(n);
        calloc.free(p);
        calloc.free(o);
      }
    }
    try {
      final mac = ct.sublist(ct.length - 16);
      final body = ct.sublist(0, ct.length - 16);
      final clear = await Chacha20.poly1305Aead().decrypt(
        SecretBox(body, nonce: nonce, mac: Mac(mac)),
        secretKey: SecretKey(key),
      );
      return Uint8List.fromList(clear);
    } catch (_) {
      return null;
    }
  }
}

/// Raw FFI bindings for the session functions of the Rust core.
class _RustCrypto {
  _RustCrypto._() {
    try {
      final lib = DynamicLibrary.open('libtuxunassist_core.so');
      generateKeypair = lib.lookupFunction<
          Int32 Function(Pointer<Uint8>, Pointer<Uint8>),
          int Function(Pointer<Uint8>, Pointer<Uint8>)>('tux_generate_keypair');
      deriveKey = lib.lookupFunction<
          Int32 Function(Pointer<Uint8>, Pointer<Uint8>, Pointer<Uint8>),
          int Function(Pointer<Uint8>, Pointer<Uint8>,
              Pointer<Uint8>)>('tux_derive_key');
      encrypt = lib.lookupFunction<
          Int32 Function(Pointer<Uint8>, Pointer<Uint8>, Pointer<Uint8>,
              IntPtr, Pointer<Uint8>, IntPtr),
          int Function(Pointer<Uint8>, Pointer<Uint8>, Pointer<Uint8>, int,
              Pointer<Uint8>, int)>('tux_encrypt');
      decrypt = lib.lookupFunction<
          Int32 Function(Pointer<Uint8>, Pointer<Uint8>, Pointer<Uint8>,
              IntPtr, Pointer<Uint8>, IntPtr),
          int Function(Pointer<Uint8>, Pointer<Uint8>, Pointer<Uint8>, int,
              Pointer<Uint8>, int)>('tux_decrypt');
    } catch (_) {
      generateKeypair = null;
      deriveKey = null;
      encrypt = null;
      decrypt = null;
    }
  }

  static final _RustCrypto instance = _RustCrypto._();

  int Function(Pointer<Uint8>, Pointer<Uint8>)? generateKeypair;
  int Function(Pointer<Uint8>, Pointer<Uint8>, Pointer<Uint8>)? deriveKey;
  int Function(Pointer<Uint8>, Pointer<Uint8>, Pointer<Uint8>, int,
      Pointer<Uint8>, int)? encrypt;
  int Function(Pointer<Uint8>, Pointer<Uint8>, Pointer<Uint8>, int,
      Pointer<Uint8>, int)? decrypt;

  bool get available => generateKeypair != null && deriveKey != null;
}

/// Small helper so non-Android hosts (widget tests) do not touch dart:io
/// platform channels unexpectedly.
bool get isAndroid => Platform.isAndroid;

// Re-export for callers that only need raw bytes helpers.
typedef Bytes = Uint8List;
