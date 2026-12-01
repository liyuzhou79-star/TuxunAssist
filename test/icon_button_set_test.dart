// v0.6.200 icon-button set pass: icon-only actions
// come in exactly one weight — the plain IconButton.
// There are no .filled / .tonal / .outlined variants
// anywhere: emphasis in this app is expressed by
// labelled buttons (the v0.6.195 button families),
// never by filling an icon button, so an icon-only
// action is always a quiet, secondary action. The
// nine sites split by surface: four in app bars
// (permissions refresh and the controller's
// send-file / send-text / disconnect — tabled in
// v0.6.199) and five at card corners (the
// received-text close, the received-file share +
// close, and the two history cards' share buttons —
// twins; their destructive partner action, clear, is
// a labelled TextButton, not an icon). The scanner's
// torch / camera-switch pair left this family in
// v0.6.203: they graduated to labelled buttons in the
// scanner's bottom control bar, where a bare glyph
// was too easy to miss on a camera page. EVERY icon
// button carries a tooltip: tooltip: occurs exactly
// nine times app-wide, one per button, and there are
// no other tooltip uses — no bare glyph is left for
// the user (or the screen reader) to guess.
// BackButton / CloseButton are zero: page back is
// the framework's bar default and dialogs close
// through labelled actions. Counts run on
// whitespace-normalised source. This ledger pins
// the census so a variant or a tooltip-less icon
// button fails here first.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() {
  final raw = Directory('lib')
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .map((f) => f.readAsStringSync())
      .join('\n');
  return raw.replaceAll(RegExp(r'\s+'), ' ');
}

int _count(String needle) => needle.allMatches(_lib()).length;

void main() {
  test('plain icon buttons are nine, variants are zero', () {
    expect(_count('IconButton('), 9);
    expect(_count('IconButton.filled'), 0);
    expect(_count('IconButton.tonal'), 0);
    expect(_count('IconButton.outlined'), 0);
  });

  test('every icon button carries the app\'s only tooltips', () {
    expect(_count('tooltip:'), 9);
    expect(_count('tooltip:'), _count('IconButton('));
  });

  test('card-corner twins keep their tooltips', () {
    // Received text + received file close buttons.
    expect(_count("tooltip: '关闭'"), 2);
    // Host + guest history share buttons.
    expect(_count("tooltip: '分享记录'"), 2);
    expect(_count("tooltip: '分享文件'"), 1);
  });

  test('no framework back or close buttons are hand-placed', () {
    expect(_count('BackButton('), 0);
    expect(_count('CloseButton('), 0);
  });
}
