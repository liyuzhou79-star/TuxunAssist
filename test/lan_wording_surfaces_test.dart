// v0.6.347 third-order cross-surface pass #135: the '局域网'
// wording — 4 occurrences. LAN means only one thing: the
// two phones must be on the same local network — it is the
// precondition for connecting, never a feature name on its
// own. Each of the four lines says its own thing: the
// failure line names the precondition, the diagnostics line
// reads this device's address, the home subtitle names the
// discovery scope, the about line states what the product
// is — and it is the only line in the library that says
// '不经过服务器'.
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
  test('total: 4 局域网 across the library', () {
    expect(_count(_lib(), '局域网'), 4);
  });

  test('failure line: the precondition, with the way back', () {
    final src = _lib();
    expect(
      _count(
        src,
        '连接失败：请确认两台手机在同一个局域网，对方正停留在“请求协助”页面。',
      ),
      1,
    );
  });

  test('diagnostics line: this device address on this network', () {
    final src = _lib();
    expect(_count(src, '局域网地址：'), 1);
  });

  test('home subtitle and about line: scope and definition', () {
    final src = _lib();
    expect(_count(src, '发现局域网里的对方设备。'), 1);
    expect(
      _count(
        src,
        '局域网同屏协助：双方同意后才能看屏幕、帮操作。画面加密直传，不经过服务器。',
      ),
      1,
    );
    expect(_count(src, '不经过服务器'), 1);
  });
}
