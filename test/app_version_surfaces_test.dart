// v0.6.220 third-order cross-surface pass #13: the app
// version is ONE hand-maintained constant (kAppVersion)
// read by its only two display faces — the home about
// line and the diagnostics text. There is no second
// source: no PackageInfo read anywhere, and no version
// literal in lib/ besides the constant's own definition
// (so no surface can show a stale hardcoded version).
// pubspec <-> constant agreement is pinned separately
// by version_consistency_test.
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
  test('one constant, two display faces', () {
    // Definition + home line + diagnostics line.
    expect(_count('kAppVersion'), 3);
    expect(_count('版本 \$kAppVersion'), 1);
    expect(_count('版本：\$kAppVersion'), 1);
  });

  test('no second version source exists', () {
    expect(_count('PackageInfo'), 0);
    // The only '0.6. literal in lib/ is the definition.
    expect(_count("'0.6."), 1);
  });

  test('the definition itself is the pinned shape', () {
    expect(_count("const String kAppVersion = '"), 1);
  });
}
