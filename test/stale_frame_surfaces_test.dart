// v0.6.228 third-order cross-surface pass #21: the
// stale-frame ruling on the controller page is ONE
// getter (_frameStale) with ONE threshold (>= 5 s
// since the last frame) — no second timer anywhere
// re-decides it. The status copy says 'a few seconds'
// with no numeral, so it can never contradict the
// threshold. The last-frame timestamp has ONE write
// point (a frame arriving), so recovery is by
// construction: a fresh frame refreshes the timestamp
// and the ruling clears itself, with no separate
// reset action to forget.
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
  test('one ruling, one threshold', () {
    // Getter definition + its single use in the status
    // category chain.
    expect(_count('_frameStale'), 2);
    expect(_count('inSeconds >= 5'), 1);
  });

  test('one timestamp write point — recovery by construction', () {
    expect(_count('_lastFrameAt = DateTime.now();'), 1);
  });

  test('one status category, one copy line', () {
    // Category value returned once + its case label.
    expect(_count("'stale'"), 2);
    expect(_count('画面几秒没更新：可能屏幕没变化，也可能已断开。'), 1);
  });

  test('the copy carries no numeral to contradict', () {
    // '几秒' is the only quantity wording in the line:
    // no digit appears in the stale sentence.
    final line = _lib()
        .split('\n')
        .firstWhere((l) => l.contains('画面几秒没更新'));
    expect(RegExp(r'[0-9]').hasMatch(line), isFalse);
  });
}
