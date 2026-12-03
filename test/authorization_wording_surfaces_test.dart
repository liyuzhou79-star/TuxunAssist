// v0.6.339 third-order cross-surface pass #127: the '授权'
// wording — 11 occurrences. Authorization means only the
// injection-layer grant: Shizuku injection or Root injection,
// with exactly three status words — 已授权 / 未授权 /
// 已 Root 未授权. It never means a system permission (that
// has its own word, #130) or the pairing consent (that is
// 同意, #113). The denied hint is the only sentence carrying
// two 授权: the refused grant and the grant the user is asked
// to give. Both settings rows are mirror sentences, and both
// 请求授权 buttons are the same tonal button shown only while
// not authorized.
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
  test('total: 11 授权 across the library', () {
    expect(_count(_lib(), '授权'), 11);
  });

  test('Shizuku: denied hint carries two 授权 in one sentence', () {
    final src = _lib();
    expect(
      _count(src, '之前拒绝过授权，请在 Shizuku 里给 TuxunAssist 授权。'),
      1,
    );
  });

  test('status labels: 已授权 twice, 未授权 twice', () {
    final src = _lib();
    // shizukuStatusLabel 704 + rootStatusLabel 50.
    expect(_count(src, '已授权'), 2);
    // shizukuStatusLabel 706 + the tail of 已 Root 未授权 48.
    expect(_count(src, '未授权'), 2);
    expect(_count(src, '已 Root 未授权'), 1);
  });

  test('settings rows: mirror subtitles, same button, thrice named', () {
    final src = _lib();
    expect(_count(src, '不开也能用，授权后走系统级注入。'), 1);
    expect(_count(src, '不开也能用，授权后走 Root 注入。'), 1);
    expect(_count(src, '授权后走'), 2);
    // Two buttons (main 1323 + 1383) + one comment naming it (668).
    expect(_count(src, '请求授权'), 3);
    expect(
      _count(src, 'notAuthorized the card already offers 请求授权 instead'),
      1,
    );
  });
}
