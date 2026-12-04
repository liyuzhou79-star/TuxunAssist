// v0.6.342 third-order cross-surface pass #130: the '权限'
// wording — 6 occurrences. Permission means only system
// permissions (projection, camera, overlay, battery whitelist,
// usage access), gathered on the permissions-check page. It
// never means the injection-layer grant — that is 授权 (#127),
// Shizuku / Root, and the two words never cross. The page
// name 权限检查 appears three times (home entry, AppBar title,
// quoted in the scanner hint) and is one name in three places.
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
  test('total: 6 权限 across the library', () {
    expect(_count(_lib(), '权限'), 6);
  });

  test('page name 权限检查: entry, title, and quoted way back', () {
    final src = _lib();
    expect(_count(src, '权限检查'), 3);
    expect(_count(src, "const Text('权限检查')"), 2);
    expect(_count(src, '去「权限检查」里开启后回来扫。'), 1);
  });

  test('loading line and necessary section: once each', () {
    final src = _lib();
    expect(_count(src, '正在检查权限…'), 1);
    expect(_count(src, "'必要权限'"), 1);
    expect(_count(src, "'可选增强'"), 1);
  });

  test('camera hint: the only named permission, twice in one sentence', () {
    final src = _lib();
    expect(_count(src, '相机权限'), 1);
    expect(
      _count(src, '相机权限没开，去「权限检查」里开启后回来扫。'),
      1,
    );
    // The other scanner branch names no permission at all.
    expect(_count(src, '相机打不开，可以先返回手动输入。'), 1);
  });
}
