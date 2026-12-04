// v0.6.365 third-order cross-surface pass #152: the '指纹'
// wording — 6 occurrences, two meanings that never mix: the
// phone's biometric app-lock vs the session key fingerprint.
// The two app-lock lines (settings explanation + lock-gate
// button) and the four key-fingerprint lines (two identical
// ends + status-row short form + main-page line) were already
// pinned by app_lock and fingerprint/key-result; this pass
// pins the total and the group counts only.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n');

int _count(String region, String needle) =>
    needle.allMatches(region).length;

void main() {
  test('total: 6 指纹 across the library', () {
    expect(_count(_lib(), '指纹'), 6);
  });

  test('key fingerprint three long forms', () {
    final src = _lib();
    expect(_count(src, '密钥指纹：'), 3);
    expect(_count(src, '指纹 \${widget.fingerprint}'), 1);
  });

  test('the two app-lock lines', () {
    final src = _lib();
    expect(_count(src, '打开应用要先用指纹或 PIN 解锁。'), 1);
    expect(_count(src, '用指纹解锁'), 1);
  });
}
