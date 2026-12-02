// v0.6.238 third-order cross-surface pass #31: the
// owner pause (v0.6.205) lives as a same-named
// field on BOTH phones with exactly one signal
// between them. On the host, the field is written
// only inside the guarded _setOwnerPaused (the
// owner's menu is its only caller) which emits the
// single 'ownerPaused' signal; on the controller,
// the twin field is assigned ONLY in that signal's
// message branch (plus the on-entry reset) — the
// controller has no local way to clear a pause and
// no message type that asks the host to resume.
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
  test('the host field has one guarded writer', () {
    expect(_count('_ownerPaused = paused'), 1);
  });

  test('one pause signal type, sent once, handled once', () {
    expect(_count("'t': 'ownerPaused'"), 1);
    expect(_count("msg['t'] == 'ownerPaused'"), 1);
  });

  test('false-assignments are declarations and one reset', () {
    // Host declaration + controller declaration +
    // controller on-entry reset; no other
    // false-assignment exists anywhere.
    expect(_count('_ownerPaused = false'), 3);
  });

  test('the setter is defined once, called from owner UI only', () {
    // Definition + the stop menu's pause + the stop
    // menu's resume + the paused banner's resume
    // button — every caller is an owner-side surface.
    expect(_count('_setOwnerPaused('), 4);
  });
}
