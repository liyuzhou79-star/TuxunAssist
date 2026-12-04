// v0.6.345 third-order cross-surface pass #133: the '地址'
// wording — 14 occurrences. Address means only one thing:
// the other phone's LAN address — either the one typed in,
// or this device's own address being read out. '对方' only
// qualifies the address the guest must type (2582, 2958);
// this device's own address never says 对方 (diagnostics,
// share text). The 2586 sentence is the only one carrying
// 地址 twice: the field name (地址格式) and the format
// standard (IP 地址). v0.6.353 adds a second twice-carrier:
// the unreachable triage sentence ('地址可能变了' + '新搜到的地址').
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
  test('total: 14 地址 across the library', () {
    expect(_count(_lib(), '地址'), 14);
  });

  test('discovery empty-state loop: one shared tail, three states', () {
    final src = _lib();
    expect(_count(src, '搜索失败，正在自动重试，也可在下面填地址。'), 1);
    expect(_count(src, '自动搜索已停止，也可在下面填地址。'), 1);
    expect(_count(src, '正在搜索附近设备，也可在下面填地址。'), 1);
    expect(_count(src, '也可在下面填地址。'), 3);
  });

  test('diagnostics and share: this device address, read-only', () {
    final src = _lib();
    expect(_count(src, '局域网地址：'), 1);
    expect(_count(src, r'地址 $ip'), 1);
    expect(
      _count(src, r'TuxunAssist 配对码 $code，5 分钟内有效，地址 $ip'),
      1,
    );
  });

  test('join page: feedback four lines, hints two', () {
    final src = _lib();
    expect(_count(src, '已填入地址，输入配对码即可。'), 1);
    expect(_count(src, '已填入地址和配对码。'), 1);
    expect(_count(src, '请填写对方的地址和 6 位配对码。'), 1);
    expect(_count(src, '地址格式不对，看起来不像完整的 IP 地址。'), 1);
    expect(
      _count(src, '点选填地址，长按改名，左滑删除；每次仍要新配对码。'),
      1,
    );
    expect(_count(src, '对方地址（如 192.168.1.23）'), 1);
  });

  test('unreachable triage sentence carries 地址 twice (v0.6.353)', () {
    final src = _lib();
    expect(
      _count(
        src,
        '找不到对方那台手机：地址可能变了，或者两台不在同一个网。让对方回到“请求协助”页，点「重新搜索」，按新搜到的地址再连。',
      ),
      1,
    );
  });
}
