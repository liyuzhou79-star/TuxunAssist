// v0.6.222 third-order cross-surface pass #15: the
// stream quality target has ONE value source
// (AppSettings.streamWidth, pushed to native capture
// at exactly two points, freshly read each time) and
// a twin wording: the settings picker's short segment
// names and the diagnostics' full labels
// (streamQualityLabel) carry the same three names as
// two literal sets — both pinned here so renaming one
// side trips the ledger. The picker's own copy states
// the honest scope: a mid-session change applies to
// the NEXT share, which matches the session-start
// push being the only in-session application point.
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
  test('one value source, two fresh push points', () {
    expect(
        _count('setStreamWidth(await AppSettings.streamWidth())'), 2);
    expect(_count('static String streamQualityLabel(int width)'), 1);
    // Definition + the diagnostics snapshot line.
    expect(_count('streamQualityLabel('), 2);
  });

  test('the three widths are enumerated once per face', () {
    expect(_count('value: 480'), 1);
    expect(_count('value: 540'), 1);
    expect(_count('value: 720'), 1);
    expect(_count("return '流畅（480）';"), 1);
    expect(_count("return '标准（540）';"), 1);
    expect(_count("return '清晰（720）';"), 1);
  });

  test('picker short names match the label names', () {
    expect(_count("label: Text('流畅')"), 1);
    expect(_count("label: Text('标准')"), 1);
    expect(_count("label: Text('清晰')"), 1);
  });

  test('the effective scope is stated on the picker itself', () {
    expect(_count('越清晰流量越大，下次共享生效。'), 1);
  });
}
