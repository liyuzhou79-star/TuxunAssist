// v0.6.186 divider set pass: the app draws separators in exactly
// three forms — a hairline between rows inside a card (two indents)
// and a 24dp breathing break between blocks — with no thickness
// override, no vertical divider and no divider theme anywhere. Elevation
// and progress stroke widths are tabled alongside as adjacent
// small sets. This ledger pins the census so a one-off separator
// or shadow fails here first.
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
  test('dividers exist in exactly the three tabled forms', () {
    // The settings 名单 entry (v0.6.206) added one hairline.
    // The join lists (v0.6.316) added two: discovered devices
    // and recent devices, same form as the home entry card.
    // The history sections (v0.6.318) added two more, same form.
    expect(_count('Divider(height: 1, indent: 16, endIndent: 16)'), 15);
    // The hidden-apps rows (v0.6.313): the same hairline, inset
    // past the 40dp icon + gap so the line starts under the text.
    expect(_count('Divider(height: 1, indent: 72, endIndent: 16)'), 1);
    expect(_count('Divider(height: 24)'), 3);
    expect(_count('Divider('), 19);
  });

  test('no divider customisation exists anywhere', () {
    expect(_count('thickness'), 0);
    expect(_count('VerticalDivider'), 0);
    expect(_count('DividerTheme'), 0);
  });

  test('elevation lives only as the two theme zeros', () {
    expect(_count('elevation: 0'), 2);
    expect(_count('elevation'), 2);
  });

  test('progress stroke widths keep their two role steps', () {
    // Inline spinners (buttons / rows) at 2.5; the countdown
    // ring's own gauge line at 3.
    expect(_count('strokeWidth: 2.5'), 3);
    expect(_count('strokeWidth: 3'), 1);
  });
}
