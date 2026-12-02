// v0.6.250 third-order cross-surface pass #43: the
// history summary line ('共 N 条 · 总时长 X') is
// built by ONE function from the very list the
// surface renders — the count is that list's
// length and the total is a fold over its stored
// durations (#42). Both history page headers and
// the diagnostics line builder call it with their
// rendered list; there is no second count source
// the summary could disagree with.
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
  test('one summary builder, three calls', () {
    expect(_count('historySummary('), 4);
    expect(_count('String historySummary(List<SessionRecord> records)'), 1);
  });

  test('each page feeds it the list it renders', () {
    expect(_count('historySummary(_hostHistory)'), 1);
    expect(_count('historySummary(_guestHistory)'), 1);
  });

  test('the total is a fold over the passed list', () {
    expect(_count('records.fold<int>'), 1);
  });

  test('the count is the passed list length', () {
    expect(_count('共 \${records.length} 条'), 1);
  });
}
