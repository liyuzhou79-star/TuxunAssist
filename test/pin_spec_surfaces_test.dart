// v0.6.232 third-order cross-surface pass #25: the
// app-lock PIN is a 6-digit fact SEPARATE from the
// pairing code (#24) — different files, different
// lifecycle. Its length rule is four same-value
// literals (settings set/confirm/change fields +
// the unlock gate field), censused per file so a
// one-field change trips the ledger. The PIN is
// persisted ONLY as 'salt:sha256(salt+pin)' under
// one settings key, verified through the one
// pinHash function; the plaintext never reaches
// storage.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n');

int _count(String needle) => needle.allMatches(_lib()).length;

int _inFile(String path, String needle) =>
    needle.allMatches(File(path).readAsStringSync()).length;

void main() {
  test('PIN field lengths agree, counted per file', () {
    expect(_inFile('lib/settings_page.dart', 'maxLength: 6'), 3);
    expect(_inFile('lib/app_lock_gate.dart', 'maxLength: 6'), 1);
  });

  test('only the salted hash is stored, under one key', () {
    expect(_count("static const String _kAppLockPin = 'app_lock_pin';"), 1);
    // Definition + verify + set path.
    expect(_count('pinHash('), 3);
  });

  test('the hash format is the documented one', () {
    final src = File('lib/app_lock.dart').readAsStringSync();
    expect("sha256.convert(utf8.encode('\$salt:\$pin'))"
        .allMatches(src)
        .length, 1);
  });

  test('the pairing-code validators stay in their own files', () {
    // #24's fact lives in lan/session files; the lock
    // files contain no pairing-code length check.
    expect(_inFile('lib/app_lock.dart', 'code.length != 6'), 0);
    expect(_inFile('lib/app_lock_gate.dart', 'code.length != 6'), 0);
  });
}
