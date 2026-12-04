// v0.6.360 third-order cross-surface pass #147: the '确认'
// wording — 9 occurrences, one meaning: somebody nods
// before things go on (the user checks the preconditions,
// the peer confirms a file, this phone confirms a request,
// the system pops a confirmation, the PIN dialog's confirm
// button). Every occurrence was already pinned by
// connect_failure/peer/lan, file, consent, and start; this
// pass re-verifies the total and the split; it does not
// re-pin the breakdown.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n');

int _count(String region, String needle) =>
    needle.allMatches(region).length;

void main() {
  test('total: 9 确认 across the library', () {
    expect(_count(_lib(), '确认'), 9);
  });

  test('triage and request: please-confirm twice, first-confirm once',
      () {
    final src = _lib();
    expect(_count(src, '请确认'), 2);
    expect(_count(src, '先确认'), 1);
  });

  test('file confirm: three forms, once each', () {
    final src = _lib();
    expect(_count(src, '没确认'), 1);
    expect(_count(src, '对方确认'), 1);
    expect(_count(src, '等确认'), 1);
  });

  test('system popup twice, PIN button once', () {
    final src = _lib();
    expect(_count(src, '系统会弹窗确认'), 2);
    expect(_count(src, "const Text('确认')"), 1);
  });
}
