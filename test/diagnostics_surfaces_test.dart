// v0.6.251 third-order cross-surface pass #44: the
// diagnostics text is assembled at ONE point (a
// single list literal in the settings page) and
// the one copy action copies exactly that list
// joined — diagnostics exist only to be copied, no
// second rendered copy can drift. Every value in
// it comes from a previously tabled single source:
// the version line reads kAppVersion (#13), the
// tier line effectiveTierLabel (#14), the quality
// line streamQualityLabel (#15). All five
// clipboard writes in the app are accounted for.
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
  test('each text assembly joins exactly once', () {
    // The settings diagnostics join + the history
    // export builder's join (#43) — one per text,
    // neither text is joined anywhere else.
    expect(_count("lines.join('\\n')"), 2);
  });

  test('the version line reads the single version source', () {
    expect(_count('版本：\$kAppVersion'), 1);
  });

  test('the tier and quality lines read their single sources', () {
    expect(_count('注入档位：\${effectiveTierLabel('), 1);
    expect(_count('画面清晰度：\${AppSettings.streamQualityLabel('), 1);
  });

  test('every clipboard write in the app is accounted for', () {
    // Pairing code x3 (#6), received text x1,
    // diagnostics x1.
    expect(_count('Clipboard.setData'), 5);
  });
}
