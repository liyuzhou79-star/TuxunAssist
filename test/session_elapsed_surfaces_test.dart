// v0.6.303 third-order cross-surface pass #96: session elapsed
// display and its format — one widget in two shapes (host full row
// with icon and '已进行', controller compact bare text) and one
// duration formatter with six call sites: the live timer, two
// history-row subtitles, two share texts and one summary line.
// The timer ticks once a second, guards mounted on every tick and
// cancels on dispose; its start is the moment the page mounts.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _elapsedWidgetRegion() {
  final src = File('lib/session_pages.dart').readAsStringSync();
  final start = src.indexOf('class _SessionElapsed extends StatefulWidget {');
  final end = src.indexOf('/// Card shown after a received', start);
  return src.substring(start, end);
}

int _count(String region, String needle) =>
    needle.allMatches(region).length;

void main() {
  test('widget: one definition, two call sites, two shapes', () {
    final pages = File('lib/session_pages.dart').readAsStringSync();
    expect(_count(pages, 'class _SessionElapsed extends'), 1);
    expect(_count(pages, '_SessionElapsed('), 3);
    expect(_count(pages, 'compact: true'), 1);
    expect(_count(pages, '已进行'), 1);
    expect(_count(pages, 'Icons.timer_outlined'), 1);
  });

  test('formatDuration: one definition, six calls', () {
    final history = File('lib/history.dart').readAsStringSync();
    expect(_count(history, 'String formatDuration(int seconds) {'), 1);
    expect(_count(history, 'formatDuration('), 4);
    final pages = File('lib/session_pages.dart').readAsStringSync();
    expect(_count(pages, 'formatDuration('), 3);
  });

  test('history rows: same time-plus-duration subtitle, twice', () {
    final pages = File('lib/session_pages.dart').readAsStringSync();
    expect(
        _count(
            pages,
            '\${formatSessionTime(r.startedUnix)} · \${formatDuration(r.durationSeconds)}'),
        2);
  });

  test('timer: one-second tick, mounted guard, dispose cancel', () {
    final reg = _elapsedWidgetRegion();
    expect(_count(reg, 'Timer.periodic(const Duration(seconds: 1)'), 1);
    expect(_count(reg, 'if (mounted) setState(() {})'), 1);
    expect(_count(reg, '_timer?.cancel()'), 1);
    expect(_count(reg, 'final DateTime _start = DateTime.now();'), 1);
    expect(_count(reg, "Text('已进行 \$text'"), 1);
  });
}
