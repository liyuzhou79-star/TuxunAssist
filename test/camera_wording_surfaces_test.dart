// v0.6.376 third-order cross-surface pass #163: the '相机'
// wording — 6 occurrences, one meaning: the phone camera
// (used for scanning). Two were unpinned and are newly pinned
// by this pass: the permissions-page row title (main:1275,
// '相机') and the diagnostics line (settings_page:371,
// '相机：${camera ? ...}'). The rest were already pinned by
// scanner, permission, ongoing, report, waiting, peer, open,
// and progress tests (cross-checked, not re-pinned here
// except as census counts). Counts are occurrences; all six
// sit on separate lines.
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
  test('total: 6 相机 across the library', () {
    expect(_count(_lib(), '相机'), 6);
  });

  test('newly pinned: permissions row title and diagnostics line', () {
    final src = _lib();
    expect(_count(src, "title: '相机'"), 1);
    expect(
        _count(src, "相机：\${camera ? '已开启' : '未开启'}"), 1);
  });

  test('scan-report sentence and scanner failure lines', () {
    final src = _lib();
    expect(_count(src, '对方用自带相机扫一扫，就能看到他的号码。'), 1);
    expect(_count(src, '相机权限没开，去「权限检查」里开启后回来扫。'), 1);
    expect(_count(src, '相机打不开，可以先返回手动输入。'), 1);
  });

  test('camera opening progress line', () {
    final src = _lib();
    expect(_count(src, '正在打开相机…'), 1);
  });
}
