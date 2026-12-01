// v0.6.190 text-style override set pass: every place a Text
// deviates from a plain textTheme slot or the ambient widget
// style, tabled as one surface of twelve sites in two classes.
// TextStyle( x6: the pairing-code entry twins carry the app's
// only hand-written size (20sp + letterSpacing 6, tabled in
// v0.6.188); four colour-only literals (hero subtitle tint;
// the three permissions status texts — the binary permission
// reads primary/error, the optional Shizuku/Root tiers read
// primary/outline because unauthorized is a neutral state
// there, tabled in v0.6.181). copyWith( x6, every one on a
// text style — there is no other copyWith in lib/: hero title
// foreground, big-code digits (bold + spacing), its expired
// face (0.38 + strikethrough, v0.6.187), the bodyMedium
// countdown-colour twins in the big-code and big-QR dialogs,
// and the frame-size chip's white labelSmall. The twelve were
// previously ledgered piecemeal by v0.6.181/187/188; this
// test pins the consolidated census so any new text override
// fails here first.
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
  test('fresh TextStyle literals are the tabled six', () {
    expect(_count('TextStyle('), 6);
    // The entry twins are the only full literals.
    expect(_count('TextStyle(fontSize: 20, letterSpacing: 6)'), 2);
  });

  test('copyWith exists only on text styles, six sites', () {
    expect(_count('copyWith('), 6);
    // The two dialogs' countdown lines are one identical form.
    expect(_count('bodyMedium?.copyWith('), 2);
    // Single-line colour swaps: hero title + frame chip.
    expect(_count('?.copyWith(color:'), 2);
  });

  test('hand-written size and weight stay single-role', () {
    expect(_count('fontSize:'), 2);
    expect(_count('fontWeight:'), 1);
  });
}
