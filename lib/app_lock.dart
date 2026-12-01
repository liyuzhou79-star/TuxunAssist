import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// App lock primitives (v0.6.207): PIN hashing and the
/// relock grace decision. Pure and unit tested — the lock
/// screen and the settings flow are thin shells over
/// these.
///
/// The PIN itself is never stored anywhere: settings keep
/// only 'salt:sha256(salt + pin)' with a random salt, so
/// the stored string cannot be read back into the PIN and
/// two phones with the same PIN store different strings.

/// Seconds in the background after which the app locks
/// again on return (v0.6.207 design card: a quick glance
/// at another app must not mean a lock round-trip).
const int relockGraceSeconds = 30;

/// A fresh random salt for a new PIN (16 bytes, hex).
String newPinSalt() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}

/// The stored form of [pin] under [salt]: 'salt:hash'.
String pinHash(String pin, String salt) {
  final digest = sha256.convert(utf8.encode('$salt:$pin'));
  return '$salt:$digest';
}

/// Whether [pin] matches a stored 'salt:hash' string.
/// Total: a malformed stored value (no separator, empty
/// parts, wrong shape) verifies as false, never throws —
/// a damaged store locks the owner out of nothing worse
/// than the documented clear-data reset.
bool verifyPin(String pin, String? stored) {
  if (stored == null || pin.isEmpty) return false;
  final at = stored.indexOf(':');
  if (at <= 0 || at == stored.length - 1) return false;
  final salt = stored.substring(0, at);
  return pinHash(pin, salt) == stored;
}

/// Whether returning to the foreground should re-lock:
/// only when the lock is on, a PIN exists, and the time
/// away exceeded the grace. [awaySeconds] is null on a
/// cold start, which always locks when armed.
bool shouldRelock({
  required int? awaySeconds,
  required bool enabled,
  required bool hasPin,
}) {
  if (!enabled || !hasPin) return false;
  if (awaySeconds == null) return true;
  return awaySeconds > relockGraceSeconds;
}
