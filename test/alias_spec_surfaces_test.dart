// v0.6.233 third-order cross-surface pass #26: the
// recent-device ALIAS is its own fact — distinct
// from the own-name resolution (#1) and the recent
// store mechanics (#17). Its length spec exists
// once (the alias dialog's maxLength 12, counted in
// grapheme clusters like every capped field), it is
// written through ONE public entry (setAlias, whose
// private implementation runs on the store's serial
// queue), and its display precedence is ruled by
// the one displayName getter (#17).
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
  test('the alias length spec exists once', () {
    final src = File('lib/session_pages.dart').readAsStringSync();
    expect('maxLength: 12'.allMatches(src).length, 1);
  });

  test('one public alias writer', () {
    // Public definition + the wrapper's internal call
    // to the private implementation (the needle is a
    // substring of '_setAlias(') + the private
    // definition + the join-page call site.
    expect(_count('setAlias('), 4);
    expect(_count('static Future<void> setAlias('), 1);
  });

  test('every dialog exit trims before it pops', () {
    // session_pages pop-with-trim sites: the text
    // composer's send (1) and BOTH alias-dialog exits
    // — keyboard done and the save button (2). An
    // all-whitespace alias therefore saves as empty,
    // which clears it and falls back to the broadcast
    // name; no exit path can save an untrimmed alias.
    final src = File('lib/session_pages.dart').readAsStringSync();
    expect('pop(_input.text.trim())'.allMatches(src).length, 3);
  });

  test('no second alias length literal exists', () {
    // Any other field capped at 12 for names would
    // be a competing spec.
    expect(_count('maxLength: 12'), 1);
  });
}
