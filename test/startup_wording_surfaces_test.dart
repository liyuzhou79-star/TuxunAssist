// v0.6.395 third-order cross-surface pass #182: the bare '启动'
// wording — 13 occurrences in five groups: capture x2, Shizuku
// x6, listener x3, launchable app x1, comment x1. The 13 were
// only ever piecemeal-pinned by earlier passes (16 files);
// no total census existed before. This pass pins only the
// total and the five-way split. Note: '启动' is not '开始'
// (#114 start_wording pins 开始） — the two words never swap jobs.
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
  test('total: 13 启动 across the library', () {
    expect(_count(_lib(), '启动'), 13);
  });

  test('split: capture x2, Shizuku x6, listener x3, launchable x1, comment x1', () {
    final src = _lib();
    expect(_count(src, '采集已启动'), 1);
    expect(
      _count(src, "_message = ok ? '采集已启动。' : '未同意或启动失败。';"),
      1,
    );
    expect(_count(src, '没启动成功'), 1);
    expect(_count(src, '用 Root 启动 Shizuku'), 1);
    expect(_count(src, '还没启动'), 1);
    expect(_count(src, '把它启动'), 1);
    expect(_count(src, '启动时提醒连接 Shizuku'), 2);
    expect(_count(src, '监听没启动'), 1);
    expect(_count(src, '监听没能启动'), 2);
    expect(_count(src, '可启动的应用'), 1);
    expect(_count(src, "rejection used to land as a false '启动失败'"), 1);
  });

  test('two lines carry two 启动 each', () {
    final src = _lib();
    expect(_count(src, '采集已启动。'), 1);
    expect(_count(src, '未同意或启动失败。'), 1);
    expect(_count(src, 'Shizuku 还没启动，先打开 Shizuku 把它启动。'), 1);
  });
}
