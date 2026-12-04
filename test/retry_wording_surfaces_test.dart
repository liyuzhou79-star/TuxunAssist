// v0.6.359 third-order cross-surface pass #146: the '重试'
// wording — 11 occurrences, one meaning: the system retries
// NSD search/broadcast on its own, in two states ('正在重试…'
// vs '已停止重试' with the next step). Every occurrence was
// already pinned by error/failure/broadcast/address/peer/
// connect_failure; this pass re-verifies the total and the
// two states; it does not re-pin the breakdown.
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
  test('total: 11 重试 across the library', () {
    expect(_count(_lib(), '重试'), 11);
  });

  test('two states: still retrying four, stopped five', () {
    final src = _lib();
    expect(_count(src, '正在重试'), 4);
    expect(_count(src, '已停止重试'), 5);
  });

  test('the two loners: auto-retry once, triage tail once', () {
    final src = _lib();
    expect(_count(src, '自动重试'), 1);
    expect(_count(src, '回到“请求协助”页重试。'), 1);
  });
}
