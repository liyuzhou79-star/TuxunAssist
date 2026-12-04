// v0.6.388 third-order cross-surface pass #175: the imperative
// 请 wording — 19 bare occurrences (raw 请 33 minus 请求 14).
// One meaning: asking the peer / the user to take the next step.
// Three lines hold two 请 each (lan_session 250/266 and
// session_pages 1339: one inside 请求, one bare). Every one of
// the 19 was already pinned line by line by earlier passes
// (regenerate, pairing_verify, expired, locked, reject_text,
// connect_failure, consent, shizuku_request_hint,
// join_connect_wait, address, input, end, fraud_warning);
// this pass pins only the total and the group split.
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
  test('total: 19 bare 请 (raw 33 minus 请求 14)', () {
    final src = _lib();
    expect(_count(src, '请'), 33);
    expect(_count(src, '请求'), 14);
    expect(_count(src, '请') - _count(src, '请求'), 19);
  });

  test('regenerate groups: 请重新生成 x7, 请对方重新生成 x3', () {
    final src = _lib();
    expect(_count(src, '请重新生成'), 7);
    expect(_count(src, '请对方重新生成'), 3);
    expect(_count(src, '配对码已失效，请重新生成。'), 5);
  });

  test('the rest: 确认 x2, 让 x1, Shizuku x3, 填写/输入/牢记 x1 each', () {
    final src = _lib();
    expect(_count(src, '请确认'), 2);
    expect(_count(src, '请让'), 1);
    expect(_count(src, '请在 Shizuku 里给 TuxunAssist 授权。'), 1);
    expect(_count(src, '请先更新 Shizuku。'), 1);
    expect(_count(src, '请稍后再试。'), 1);
    expect(_count(src, '请填写'), 1);
    expect(_count(src, '请输入'), 1);
    expect(_count(src, '请牢记'), 1);
  });
}
