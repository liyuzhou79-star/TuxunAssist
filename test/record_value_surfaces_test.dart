// v0.6.215 third-order cross-surface pass #8: an ended
// session's duration and frame rate are one pair of facts
// with exactly TWO writers — the two session pages, each
// constructing its SessionRecord once at teardown behind
// the exactly-once guard. The fps provenance differs by
// role on purpose (the host stores the average the
// controller reported; the controller stores its own
// measured receive average). Every later surface — both
// history row sets, the home latest-session card, both
// share texts, the card summary — only READS the stored
// fields through the same formatters and the same fps
// guard; none recomputes a duration from the start time.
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
  test('exactly two record writers, one per side', () {
    expect(_count('SessionHistory.add(SessionRecord('), 2);
    // The duration is computed from the page clock only at
    // those two writers — never at a display surface.
    expect(
        _count('durationSeconds: DateTime.now().difference(_startedAt)'),
        2);
  });

  test('fps provenance is one field per role', () {
    expect(_count('fps: _peerFps'), 1); // host: peer-reported
    expect(_count('fps: _sessionAvgFps()'), 1); // guest: measured
  });

  test('every re-presentation reads the stored fields', () {
    // history.dart (latest line + share text) x2 and the
    // two history row builders x2 — same formatter, same
    // stored field, on all four.
    expect(_count('formatDuration(r.durationSeconds)'), 4);
    expect(_count('formatFps(r.fps!)'), 4);
  });

  test('shared builders have one definition each', () {
    // Definition + share-text embed + both cards' hint rows.
    expect(_count('historySummary('), 4);
    // Definition + host call + guest call.
    expect(_count('historyShareText('), 3);
    // Definition + the home card.
    expect(_count('latestSessionLine('), 2);
  });
}
