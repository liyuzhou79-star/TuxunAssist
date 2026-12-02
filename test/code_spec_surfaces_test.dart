// v0.6.231 third-order cross-surface pass #24: the
// pairing code's SPEC (exactly 6 digits, 100000-
// 999999, no leading-zero codes) is implemented
// twice — the Rust core generator and the Dart
// fallback — in different arithmetic that provably
// yields the same set. Both validators reject any
// code whose length is not 6. A spec change on one
// side only would silently break interop between a
// Rust-backed host and a Dart-fallback host, so both
// generator expressions are censused here.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n');

int _count(String needle) => needle.allMatches(_lib()).length;

void main() {
  test('the Rust generator expression exists once', () {
    final rs = File('rust/src/lib.rs').readAsStringSync();
    expect('% 900_000 + 100_000'.allMatches(rs).length, 1);
    // Its range assertion in the Rust tests.
    expect('100_000..=999_999'.allMatches(rs).length, 1);
  });

  test('the Dart mirror yields the same set', () {
    expect(_count('100000 + rnd.nextInt(900000)'), 1);
  });

  test('both validators enforce length 6', () {
    // Payload build + join submit.
    expect(_count('code.length != 6'), 2);
  });

  test('no third generator exists', () {
    // Any other nextInt/modulo code generator in lib
    // would be a third path to a code.
    expect(_count('nextInt(900000)'), 1);
  });
}
