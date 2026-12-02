// v0.6.254 third-order cross-surface pass #47: the
// history export text is built by ONE function
// (historyShareText) whose only consumers are the
// two history pages' share actions, each passing
// the list it renders (#43). The export's second
// line IS historySummary itself — no export-only
// summary computation exists — under a single
// fixed title line, and the per-record lines come
// from the same line builders and formatters
// (#41/#42) as every other history surface.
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
  test('one export builder, two share consumers', () {
    expect(_count('historyShareText('), 3);
    expect(_count('String historyShareText(List<SessionRecord> records)'),
        1);
  });

  test('each page exports the list it renders', () {
    expect(_count('historyShareText(_hostHistory)'), 1);
    expect(_count('historyShareText(_guestHistory)'), 1);
  });

  test('one fixed title line', () {
    expect(_count("'TuxunAssist 协助记录'"), 1);
  });

  test('the export reuses the one summary', () {
    // Inside the builder, the summary call is the
    // #43 call site.
    final src = File('lib/history.dart').readAsStringSync();
    expect('historySummary(records)'.allMatches(src).length, 1);
  });
}
