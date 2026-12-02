// v0.6.242 third-order cross-surface pass #35: the
// consumer side of the key receipt (#34 pinned the
// sends). The controller has ONE keyResult branch
// and ONE reader of the ok flag, using the total
// read — anything that is not exactly true is a
// failure, so a malformed receipt can never pose
// as success. Failure feedback is a single snackbar
// wording shared by the gated refusal and a real
// dispatch failure (the most common cause; recorded
// as the standing wording, not split per cause).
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
  test('one consumer branch for key receipts', () {
    expect(_count("msg['t'] == 'keyResult'"), 1);
  });

  test('the ok flag is read once, totally', () {
    expect(_count("msg['ok'] != true"), 1);
  });

  test('one failure wording', () {
    expect(_count('对方未开启无障碍或 Shizuku，快捷键没生效。'), 1);
  });

  test('the sends stay at the two pinned points', () {
    // Gated refusal + real dispatch result (#34).
    expect(_count("'t': 'keyResult'"), 2);
  });
}
