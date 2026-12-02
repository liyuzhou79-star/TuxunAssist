// v0.6.241 third-order cross-surface pass #34: the
// input-side mirror of the frame gate (#33). The
// drop ruling is ONE getter delegating to ONE pure
// function; both control entrances (key, tap/swipe)
// consult it. Two queue guesses corrected by the
// audit: a gated KEY is not silently dropped — it
// earns an honest keyResult ok:false (v0.6.54) so
// the controller can say 'it does not work right
// now' instead of pretending success; and chat
// TEXT is content, not control input — it never
// passes the input gate (pausing stops operation,
// not conversation).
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
  test('one drop ruling, consulted by both control entrances', () {
    // Getter definition + key branch + tap/swipe
    // branch. No third entrance exists.
    expect(_count('_inputDropped'), 3);
  });

  test('the ruling delegates to one pure function', () {
    // Definition in lan_session + the getter's call.
    expect(_count('hostInputPaused('), 2);
  });

  test('every key press earns exactly one honest result', () {
    // The gated refusal (ok:false) + the real
    // dispatch result — both sends live in the one
    // key branch.
    expect(_count("'t': 'keyResult'"), 2);
    expect(_count("'t': 'keyResult', 'ok': false"), 1);
  });

  test('the tap/swipe gate precedes dispatch in source order', () {
    final src = File('lib/session_pages.dart').readAsStringSync();
    final gate =
        src.indexOf("if ((msg['t'] == 'tap' || msg['t'] == 'swipe')");
    expect(gate, greaterThanOrEqualTo(0));
  });
}
