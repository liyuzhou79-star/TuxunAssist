// v0.6.300 third-order cross-surface pass #93: the join page's
// pre-connect validation and waiting faces — two validation lines
// before the attempt starts, one broken-IP predicate, two waiting
// faces (status line + spinning button), and the _connecting flag's
// one-true/three-false lifecycle with row taps frozen while waiting
// (delete and rename deliberately stay live).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _joinRegion() {
  final src = File('lib/session_pages.dart').readAsStringSync();
  final start = src.indexOf('class _JoinPageState');
  final end = src.indexOf('class _ScanOverlayPainter', start);
  return src.substring(start, end);
}

int _count(String region, String needle) =>
    needle.allMatches(region).length;

void main() {
  test('two validation lines, both before the attempt starts', () {
    final reg = _joinRegion();
    expect(_count(reg, '请填写对方的地址和 6 位配对码。'), 1);
    expect(_count(reg, '地址格式不对，看起来不像完整的 IP 地址。'), 1);
    final setTrue = reg.indexOf('_connecting = true;');
    expect(
        reg.indexOf('请填写对方的地址和 6 位配对码。') < setTrue, isTrue);
    expect(reg.indexOf('地址格式不对，看起来不像完整的 IP 地址。') < setTrue,
        isTrue);
  });

  test('broken-IP predicate: one definition, one call', () {
    final lib = File('lib/lan_session.dart').readAsStringSync();
    expect(_count(lib, 'bool looksLikeBrokenIpv4(String host) {'), 1);
    final join = _joinRegion();
    expect(_count(join, 'looksLikeBrokenIpv4(host)'), 1);
  });

  test('two waiting faces: status line + spinning disabled button', () {
    final reg = _joinRegion();
    expect(_count(reg, '正在连接，等待对方点“同意”…'), 1);
    expect(_count(reg, "Text('连接中…')"), 1);
    expect(_count(reg, 'CircularProgressIndicator('), 1);
    expect(_count(reg, "key: ValueKey<String>('connecting')"), 1);
  });

  test('_connecting lifecycle and frozen row taps', () {
    final reg = _joinRegion();
    expect(_count(reg, 'bool _connecting = false;'), 1);
    expect(_count(reg, '_connecting = true;'), 1);
    expect(_count(reg, '_connecting = false'), 4);
    expect(_count(reg, 'onTap: _connecting'), 2);
    expect(_count(reg, 'if (!_connecting) _connect();'), 1);
  });
}
