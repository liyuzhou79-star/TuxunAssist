// v0.6.369 third-order cross-surface pass #156: the '敏感'
// wording — 5 occurrences, one meaning: an app or screen
// that triggers the automatic black-screen pause. All five
// were already pinned by pause/share (the comment and the
// two pause faces) and pause/about_page (the settings and
// about lines) — this pass pins the total and the group
// counts only.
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
  test('total: 5 敏感 across the library', () {
    expect(_count(_lib(), '敏感'), 5);
  });

  test('pause sentence: 敏感应用已暂停共享 ×3', () {
    expect(_count(_lib(), '敏感应用已暂停共享'), 3);
  });

  test('settings and about: one line each', () {
    final src = _lib();
    expect(_count(src, '敏感应用自动暂停'), 1);
    expect(_count(src, '敏感画面会自动变黑'), 1);
  });
}
