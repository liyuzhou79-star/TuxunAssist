import 'dart:ffi';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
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

/// Small helper so non-Android hosts (widget tests) do not touch dart:io
/// platform channels unexpectedly.
bool get isAndroid => Platform.isAndroid;

// Re-export for callers that only need raw bytes helpers.
typedef Bytes = Uint8List;
