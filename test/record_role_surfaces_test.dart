// v0.6.257 third-order cross-surface pass #50: a
// record's role is stored as a string ('host' /
// 'guest') and read through ONE derived getter —
// presentation never compares the raw string. The
// decode is total with a host default: anything
// not exactly 'guest' (including a missing role in
// legacy records) parses as host, matching the era
// when only host records existed. The direction
// wording is produced at one ternary in the line
// builder; list separation is the same where-
// filter shape everywhere.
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
  test('one derived guest getter', () {
    expect(_count("bool get isGuest => role == 'guest';"), 1);
  });

  test('one decode, defaulting to host', () {
    expect(_count("raw['role'] == 'guest' ? 'guest' : 'host'"), 1);
    expect(_count("'role': role"), 1);
  });

  test('the direction wording is produced once', () {
    // The two words are common UI vocabulary; the
    // record-line direction PAIR is produced only
    // by this one ternary in the line builder.
    expect(_count("r.isGuest ? '协助别人' : '请求协助'"), 1);
  });

  test('list separation uses the same filter shape', () {
    // Per direction: the home split, one page split
    // and the diagnostics count — three each.
    expect(_count('.where((r) => r.isGuest)'), 3);
    expect(_count('.where((r) => !r.isGuest)'), 3);
  });
}
