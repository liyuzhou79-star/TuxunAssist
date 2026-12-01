// v0.6.210 third-order cross-surface pass #3: a quantity
// is ONE fact with ONE format. Each format has exactly
// one definition point (formatFps / formatDuration /
// formatSessionTime / formatBytes); surfaces call the
// formatter, they never hand-build a look-alike literal
// — a hand-built twin matches today and drifts the day
// the definition changes. The countdown phrase is the
// one ruled exception: a four-character core phrase
// shared by four surfaces, pinned by census instead of
// a shared helper.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tuxunassist/history.dart';

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n');

int _count(String needle) => needle.allMatches(_lib()).length;

void main() {
  test('fps format has one definition and six call sites', () {
    // Definition in history.dart; calls: history line
    // builders x2, history rows on both pairing pages x2,
    // host banner x1, controller live readout x1 (routed
    // through formatFps in v0.6.210).
    expect(_count('formatFps('), 7);
    // The literal unit text survives only in the
    // definition and its doc example.
    expect(_count('帧/秒'), 2);
  });

  test('decimal precision lives only inside the formatters', () {
    // formatFps x1 + formatBytes KB/MB x2. Any new surface
    // wanting a decimal must go through a formatter.
    expect(_count('toStringAsFixed'), 3);
  });

  test('duration and date formats are single-definition', () {
    expect(_count('formatDuration('), 7); // 1 def + 6 calls
    expect(_count('formatSessionTime('), 6); // 1 def + 5 calls
    expect(_count('formatBytes('), 3); // 1 def + 2 calls
  });

  test('countdown phrase holds one shape on four surfaces', () {
    // Big-code and big-QR dialogs: verbatim twins.
    expect(_count('还剩 \$_left 秒'), 2);
    // Pairing-card countdown row (with its rule tail).
    expect(_count('还剩 \$left 秒，只能用一次。'), 1);
    // Reconnect line (the phrase as a suffix).
    expect(_count('（还剩 \$secondsLeft 秒）'), 1);
  });

  test('formatFps matches its documented example', () {
    expect(formatFps(2.75), '约 2.8 帧/秒');
  });
}
