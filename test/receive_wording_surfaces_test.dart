// v0.6.366 third-order cross-surface pass #153: the '接收'
// wording — 6 occurrences, one meaning: accepting a file
// the peer offers. Only two are user-visible (the dialog
// button and the 60-second timeout line); the other four are
// comments pinning the same rule (the tap confirms the
// offered name and size; the expectation covers one file,
// 60 seconds, never the next leg). The two visible lines were
// already pinned by file_transfer/file_answer; this pass pins
// the total and the group counts only.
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
  test('total: 6 接收 across the library', () {
    expect(_count(_lib(), '接收'), 6);
  });

  test('the two user-visible lines', () {
    final src = _lib();
    expect(_count(src, "const Text('接收')"), 1);
    expect(_count(src, '对方的文件没发过来，这次接收已取消。'), 1);
  });

  test('four comment mentions of the tap', () {
    final src = _lib();
    expect(_count(src, '接收 tap'), 3);
    expect(_count(src, 'tapped 接收 for'), 1);
  });
}
