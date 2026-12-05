// v0.6.411 third-order cross-surface pass #198: the bare '注入'
// wording — 8 occurrences in five groups: 注入方式 x2,
// 注入档位 x1, Root 注入 x3, Shizuku 注入 x1, 系统级注入 x1.
// The eight were only ever piecemeal-pinned by earlier passes
// (#14 injection tiers, #67 status labels); no total census
// existed before. This pass pins only the total and the
// five-way split. Note: 'Root 注入' x3 includes main 1375's
// '走 Root 注入' — pin the tier sentences by their full text.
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
  test('total: 8 注入 across the library', () {
    expect(_count(_lib(), '注入'), 8);
  });

  test('split: method x2, tier x1, Root x3, Shizuku x1, system-level x1', () {
    final src = _lib();
    expect(_count(src, '注入方式'), 2);
    expect(_count(src, '注入档位'), 1);
    expect(_count(src, 'Root 注入'), 3);
    expect(_count(src, 'Shizuku 注入'), 1);
    expect(_count(src, '系统级注入'), 1);
  });

  test('the two 注入方式 titles and the 注入档位 line', () {
    final src = _lib();
    expect(_count(src, "title: const Text('注入方式')"), 2);
    expect(_count(src, '注入档位：'), 1);
  });

  test('the five tier sentences, each x1', () {
    final src = _lib();
    expect(_count(src, "if (rootStatus == 'authorized') return 'Root 注入';"), 1);
    expect(_count(src, "if (shizukuStatus == 'authorized') return 'Shizuku 注入';"), 1);
    expect(_count(src, "title: const Text('Root 注入')"), 1);
    expect(_count(src, '不开也能用，授权后走 Root 注入。'), 1);
    expect(_count(src, '不开也能用，授权后走系统级注入。'), 1);
  });
}
