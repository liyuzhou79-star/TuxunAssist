// v0.6.274 third-order cross-surface pass #67: the
// Shizuku and Root status codes are turned into
// Chinese in exactly ONE place each. Three label
// functions (shizukuStatusLabel, rootStatusLabel,
// effectiveTierLabel) each have one definition and
// two call sites (permissions page + settings
// diagnostics / tier row); the request hint and the
// two switch predicates each have one definition
// and their single consumers; raw status comparisons
// decide visibility and colour only, never wording.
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
  test('three label functions, one definition two calls each', () {
    expect(_count('shizukuStatusLabel('), 3);
    expect(_count('String shizukuStatusLabel('), 1);
    expect(_count('rootStatusLabel('), 3);
    expect(_count('String rootStatusLabel('), 1);
    expect(_count('effectiveTierLabel('), 3);
    expect(_count('String effectiveTierLabel('), 1);
  });

  test('hint and switches, one definition each', () {
    expect(_count('shizukuRequestHint('), 3);
    expect(_count('String? shizukuRequestHint('), 1);
    expect(_count('shizukuShowOpenApp('), 2);
    expect(_count('bool shizukuShowOpenApp('), 1);
    expect(_count('shizukuLaunchPromptWanted('), 2);
    expect(_count('bool shizukuLaunchPromptWanted('), 1);
  });

  test('Chinese labels live only in the label functions', () {
    expect(_count("'已授权'"), 2);
    expect(_count("'未授权'"), 1);
    expect(_count("'未安装'"), 1);
    expect(_count("'不可用'"), 2);
    expect(_count("'未检测到 Root'"), 1);
    expect(_count("'已 Root 未授权'"), 1);
    expect(_count("'Shizuku 注入'"), 1);
  });

  test('raw comparisons decide visibility only', () {
    expect(_count('_shizuku =='), 3);
    expect(_count('_root =='), 3);
  });
}
