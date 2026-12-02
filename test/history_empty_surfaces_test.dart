// v0.6.277 third-order cross-surface pass #70: the
// history empty state is one sentence on both
// session pages (same icon, same line, same guard
// shape); the non-empty branch is one sentence on
// both pages too; and the places with no record
// deliberately render nothing instead of an empty
// line (recent devices, home latest card). The
// discovery empty state stays on discoveryEmptyText
// (pinned in #55) and is only cross-checked here.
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
  test('one empty line, two pages, same icon', () {
    expect(_count("'还没有协助记录。'"), 2);
    expect(_count('Icons.history_outlined'), 2);
    expect(_count('_hostHistory.isEmpty'), 1);
    expect(_count('_guestHistory.isEmpty'), 1);
  });

  test('non-empty branch, one sentence both pages', () {
    expect(_count('左滑可删单条。'), 2);
  });

  test('no record renders nothing, deliberately', () {
    expect(_count('_recents.isNotEmpty'), 1);
    expect(_count('_latest != null'), 2);
  });

  test('discovery empty still goes through one function', () {
    expect(_count('discoveryEmptyText('), 2);
    expect(_count('String discoveryEmptyText('), 1);
  });
}
