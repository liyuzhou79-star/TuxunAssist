// v0.6.249 third-order cross-surface pass #42: a
// duration has ONE text shape (formatDuration,
// defined once, called at six points: two history
// line builders, two history renders paired with
// the start time, the history summary's summed
// total, and the live elapsed widget formatting
// its own live difference). The STORED duration
// is computed exactly twice in the app — once per
// record writer (#8) — always from the record
// anchor _startedAt (#10), never from the live
// widget's _start; renders read the stored field
// and never recompute from timestamps.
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
  test('one duration formatter, six calls', () {
    expect(_count('formatDuration('), 7);
    expect(_count('String formatDuration(int seconds)'), 1);
  });

  test('the stored duration is computed at the two record builds', () {
    expect(
        _count(
            'durationSeconds: DateTime.now().difference(_startedAt).inSeconds'),
        2);
  });

  test('the stored duration is never computed from the widget anchor', () {
    expect(_count('durationSeconds: DateTime.now().difference(_start)'), 0);
  });

  test('one serialization key for the duration', () {
    expect(_count("'dur': durationSeconds"), 1);
  });
}
