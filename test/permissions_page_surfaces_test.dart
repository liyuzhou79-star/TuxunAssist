// v0.6.280 third-order cross-surface pass #73: the
// permissions page is one page with two sections.
// The first frame is a checking face, never false
// all-off defaults; the necessary section has two
// hand-built cards plus three shared rows; the
// optional section has three cards; and there is
// no Switch on the page — a permission is
// system-owned state, not an app setting (v0.6.196).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n');

int _count(String needle) => needle.allMatches(_lib()).length;

void main() {
  test('one page, two entries', () {
    expect(_count('PermissionsPage('), 3);
    expect(_count('class PermissionsPage'), 1);
  });

  test('first frame checks before showing', () {
    expect(_count("'正在检查权限…'"), 1);
    // _loaded is also used by the settings page; the
    // permissions page's own five uses live in main.dart.
    final main = File('lib/main.dart').readAsStringSync();
    expect('_loaded'.allMatches(main).length, 5);
  });

  test('two sections, one header builder', () {
    expect(_count('_sectionHeader('), 3);
    expect(_count("'必要权限'"), 1);
    expect(_count("'可选增强'"), 1);
  });

  test('shared rows, six calls, no switches', () {
    expect(_count('_specialRow('), 7);
    expect(_count("'请求授权'"), 2);
    // Every "Switch" hit on the page is a fadeSwitch
    // animation call, never a Switch widget.
    final lines = File('lib/main.dart').readAsLinesSync();
    final start = lines.indexWhere((l) => l.contains('class PermissionsPage'));
    final region = lines.sublist(start, 1485).join('\n');
    final switchHits = 'Switch('.allMatches(region).length;
    final fadeHits = 'fadeSwitch('.allMatches(region).length;
    expect(switchHits, fadeHits);
    expect(fadeHits, greaterThan(0));
  });
}
