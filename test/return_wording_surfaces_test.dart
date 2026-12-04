// v0.6.391 third-order cross-surface pass #178: the '返回'
// wording — 3 occurrences, one meaning: going back to manual
// entry when scanning fails (x2), plus the controller's Back
// shortcut key (x1, a different action that happens to share
// the word). All three were already pinned line by line by
// earlier passes (scanner_error, scanner_surfaces,
// permission_wording, camera_wording, input_wording,
// shortcut_keys_surfaces); this pass pins only the total
// and the split.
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
  test('total: 3 返回 across the library', () {
    expect(_count(_lib(), '返回'), 3);
  });

  test('back to manual entry: 返回手动输入 x2', () {
    final src = _lib();
    expect(_count(src, '返回手动输入'), 2);
    expect(_count(src, '相机打不开，可以先返回手动输入。'), 1);
  });

  test('controller Back key: label 返回 x1', () {
    final src = _lib();
    expect(_count(src, "label: const Text('返回')"), 1);
  });
}
