// v0.6.301 third-order cross-surface pass #94: the diagnostics
// snapshot — 27 own-device lines built in one place, read fresh
// every time (26 before v0.6.353 added the last-failure line).
// Nine on/off lines share one ternary shape; five label
// functions are reused, never rewritten; copy button, title and
// copied-feedback each appear once.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _copyDiagnosticsRegion() {
  final src = File('lib/settings_page.dart').readAsStringSync();
  final start = src.indexOf('Future<void> _copyDiagnostics() async {');
  final end = src.indexOf('  @override', start);
  return src.substring(start, end);
}

String _snapshotLinesRegion() {
  final reg = _copyDiagnosticsRegion();
  final start = reg.indexOf('final lines = <String>[');
  final end = reg.indexOf('];', start);
  return reg.substring(start, end);
}

int _count(String region, String needle) =>
    needle.allMatches(region).length;

void main() {
  test('snapshot: 27 lines, one builder, one call', () {
    final lines = _snapshotLinesRegion()
        .split('\n')
        .where((l) => l.startsWith("      '"))
        .length;
    expect(lines, 27);
    final lib = File('lib/settings_page.dart').readAsStringSync();
    expect(_count(lib, '_copyDiagnostics'), 2);
  });

  test('on/off lines: nine pairs, one shape', () {
    final reg = _snapshotLinesRegion();
    expect(_count(reg, '已开启'), 9);
    expect(_count(reg, '未开启'), 9);
  });

  test('label functions reused once each, never rewritten', () {
    final reg = _snapshotLinesRegion();
    expect(_count(reg, 'shizukuStatusLabel('), 1);
    expect(_count(reg, 'rootStatusLabel('), 1);
    expect(_count(reg, 'effectiveTierLabel('), 1);
    expect(_count(reg, 'captureStopReasonLabel('), 1);
    expect(_count(reg, 'streamQualityLabel('), 1);
  });

  test('copy face: button, title and feedback once each', () {
    final lib = File('lib/settings_page.dart').readAsStringSync();
    expect(_count(lib, '复制诊断信息'), 1);
    expect(_count(lib, 'TuxunAssist 诊断信息'), 1);
    expect(_count(lib, '诊断信息已复制。'), 1);
    expect(_count(lib, '诊断信息'), 3);
  });
}
