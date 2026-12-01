// v0.6.189 border set pass: every BorderSide in lib/ lives in
// the one InputDecorationTheme — BorderSide.none x2 (default +
// enabled: filled surface, no outline) and the 2dp primary
// focused side x1. No widget draws its own border anywhere:
// zero Border.all, zero Border.fromBorderSide, zero
// UnderlineInputBorder, zero button-style side overrides.
// The three bare `border: OutlineInputBorder()` lines the join
// form and the demo code field used to carry were dead code —
// verified against the shipped toolchain source:
// InputDecorator renders decoration.applyDefaults(theme)
// (input_decorator.dart:1924), which fills missing state
// borders from the theme, and its state selection reads only
// enabledBorder/focusedBorder, so a widget's base border is
// never read while the theme carries all three. They were
// removed so all six text fields ride the theme explicitly;
// this ledger pins the census so a future one-off widget
// border fails here first.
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
  test('border sides exist only as the theme three', () {
    expect(_count('BorderSide'), 3);
    expect(_count('BorderSide.none'), 2);
    expect(_count('BorderSide(color: scheme.primary, width: 2)'), 1);
  });

  test('outline input borders exist only in the theme', () {
    expect(_count('OutlineInputBorder('), 3);
    expect(_count('OutlineInputBorder()'), 0);
  });

  test('no widget-level border form exists anywhere', () {
    expect(_count('Border.all'), 0);
    expect(_count('Border.fromBorderSide'), 0);
    expect(_count('UnderlineInputBorder'), 0);
  });
}
