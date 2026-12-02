// v0.6.243 third-order cross-surface pass #36: the
// file offer's answer is one message type built at
// exactly two points — the receiver's confirm
// dialog result, and the app-lock straight refusal
// (ok:false without a dialog, v0.6.207). The
// sender waits on ONE Completer resolved by ONE
// dispatch case; local teardown/timeout can only
// ever complete it with FALSE — an accept can
// never be fabricated locally, it can only arrive
// from the peer's actual tap.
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
  test('the dialog answer is constructed once', () {
    expect(_count("'t': 'fileAnswer', 'ok': ok"), 1);
  });

  test('the lock refusal is constructed once', () {
    expect(_count("'t': 'fileAnswer', 'ok': false"), 1);
  });

  test('one dispatch case resolves the wait', () {
    expect(_count("case 'fileAnswer':"), 1);
  });

  test('teardown can only fabricate a decline', () {
    expect(_count('answer.complete(false)'), 1);
    expect(_count('answer.complete(true)'), 0);
  });
}
