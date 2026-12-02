// v0.6.267 third-order cross-surface pass #60: the report-number
// host faces — one pure function computes the short number
// (reportTail, one definition, four calls: the host row + three
// server-side checks), one function builds the report URL, one
// completes a typed tail number, and the host card's six lines
// each appear once.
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
  test('one tail function, four calls', () {
    expect(_count('reportTail('), 5);
    expect(_count('int? reportTail('), 1);
  });

  test('one report-url function, one call; one completion, two calls', () {
    expect(_count('buildReportUrl('), 2);
    expect(_count('String buildReportUrl('), 1);
    expect(_count('completeTailAddress('), 3);
    expect(_count('String? completeTailAddress('), 1);
  });

  test('each host-face line appears once', () {
    expect(_count("Text('扫码报号',"), 1);
    expect(_count('对方用自带相机扫一扫，就能看到他的号码。'), 1);
    expect(_count('扫码报号暂时不可用。'), 1);
    expect(_count('刚刚扫码的设备'), 1);
    expect(_count('刚刚扫码的就是这台。'), 1);
    expect(_count('或扫码连接'), 1);
    expect(_count("const Text('带入')"), 1);
    expect(_count("const Text('已带入')"), 1);
  });
}
