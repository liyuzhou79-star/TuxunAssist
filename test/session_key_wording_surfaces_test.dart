// v0.6.399 third-order cross-surface pass #186: the bare '密钥'
// wording — 5 occurrences in three groups: key fingerprint x3,
// Rust key-agreement failure x1, session key not yet built x1.
// Every one of the 5 was already pinned line by line by earlier
// passes (fingerprint_wording pinned the fingerprint x3,
// failure_wording pinned the Rust failure, session_wording
// pinned the not-yet-built line); no total census existed
// before. This pass pins only the total and the three-way split.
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
  test('total: 5 密钥 across the library', () {
    expect(_count(_lib(), '密钥'), 5);
  });

  test('split: fingerprint x3, Rust failure x1, not-yet-built x1', () {
    final src = _lib();
    expect(_count(src, '密钥指纹'), 3);
    expect(_count(src, 'Rust 密钥协商失败'), 1);
    expect(_count(src, '会话密钥尚未建立'), 1);
  });

  test('the fingerprint lines: twin pair plus the local card line', () {
    final src = _lib();
    expect(
      _count(src, r"'密钥指纹：${widget.fingerprint}（与对方一致才对）'"),
      2,
    );
    expect(_count(src, r"'密钥指纹：$_fingerprint'"), 1);
  });
}
