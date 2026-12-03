// v0.6.302 third-order cross-surface pass #95: the Shizuku
// permission-request hint — one function, five result codes, one
// sentence each, null by default; two call sites share the same
// shape (request, wait 1s, refresh, SnackBar only when the hint is
// non-null). Root has no equivalent hint: its request returns a
// bare bool whose result is dropped and whose status label flips
// on refresh — the asymmetry is structural, not a gap.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _hintFunctionRegion() {
  final src = File('lib/native_bridge.dart').readAsStringSync();
  final start = src.indexOf('String? shizukuRequestHint(String code) {');
  final end = src.indexOf('\n}\n', start) + 3;
  return src.substring(start, end);
}

int _count(String region, String needle) =>
    needle.allMatches(region).length;

void main() {
  test('hint function: five codes, five sentences, default null', () {
    final reg = _hintFunctionRegion();
    expect(_count(reg, 'case '), 5);
    expect(_count(reg, "'denied'"), 1);
    expect(_count(reg, "'notRunning'"), 1);
    expect(_count(reg, "'notInstalled'"), 1);
    expect(_count(reg, "'unsupported'"), 1);
    expect(_count(reg, "'unavailable'"), 1);
    expect(_count(reg, '之前拒绝过授权，请在 Shizuku 里给 TuxunAssist 授权。'), 1);
    expect(_count(reg, 'Shizuku 还没启动，先打开 Shizuku 把它启动。'), 1);
    expect(_count(reg, '这台手机还没装 Shizuku。'), 1);
    expect(_count(reg, 'Shizuku 版本太旧，请先更新 Shizuku。'), 1);
    expect(_count(reg, '暂时连不上 Shizuku，请稍后再试。'), 1);
    expect(_count(reg, 'return null'), 1);
  });

  test('two call sites, one definition', () {
    final main = File('lib/main.dart').readAsStringSync();
    expect(_count(main, 'shizukuRequestHint('), 2);
    final bridge = File('lib/native_bridge.dart').readAsStringSync();
    expect(_count(bridge, 'shizukuRequestHint('), 1);
  });

  test('both call sites show the hint only when non-null', () {
    final main = File('lib/main.dart').readAsStringSync();
    expect(_count(main, 'SnackBar(content: Text(hint))'), 2);
    expect(_count(main, 'hint != null'), 2);
  });

  test('Root asymmetry: same button words, no hint function', () {
    final main = File('lib/main.dart').readAsStringSync();
    expect(_count(main, '请求授权'), 2);
    expect(_count(main, 'await NativeBridge.requestRootAccess();'), 1);
    final lib = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .map((f) => f.readAsStringSync())
        .join('\n');
    expect(_count(lib, 'rootRequestHint'), 0);
    final bridge = File('lib/native_bridge.dart').readAsStringSync();
    expect(_count(bridge, 'static Future<bool> requestRootAccess'), 1);
  });
}
