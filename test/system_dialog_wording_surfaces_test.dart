// v0.6.400 third-order cross-surface pass #187: the bare '弹窗'
// wording — 3 occurrences in two groups: the system will pop a
// confirmation x2, the system pop-up consent x1. Both lines were
// already pinned line by line by earlier passes (start_wording
// pinned the two confirmation sentences, consent/share/about
// pinned the every-time rule); no total census existed before.
// This pass pins only the total and the two-way split.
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
  test('total: 3 弹窗 across the library', () {
    expect(_count(_lib(), '弹窗'), 3);
  });

  test('split: confirmation x2, every-time consent x1', () {
    final src = _lib();
    expect(_count(src, '系统会弹窗确认'), 2);
    expect(_count(src, '系统弹窗同意'), 1);
  });

  test('the two sentences, each pinned once', () {
    final src = _lib();
    expect(_count(src, '未开始，开始时系统会弹窗确认。'), 1);
    expect(_count(src, '每次共享都要系统弹窗同意，不能后台偷开'), 1);
  });
}
