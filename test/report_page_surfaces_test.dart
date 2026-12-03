// v0.6.299 third-order cross-surface pass #92: the report-visitor
// page — one static HTML page, no scripts, no forms. Platform split
// and deep link each have one definition and one call; every literal
// on the page appears once, except the title sentence which is the
// same sentence in <title> and on the page. The deep link carries no
// pairing code and the join-link validator drops anything it cannot
// take a tail number from.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _report() => File('lib/scan_report.dart').readAsStringSync();

int _count(String region, String needle) =>
    needle.allMatches(region).length;

void main() {
  test('platform split: one definition, one call each', () {
    final reg = _report();
    expect(_count(reg, 'bool reportUaIsIos(String ua) =>'), 1);
    expect(_count(reg, 'bool reportUaIsAndroid(String ua) =>'), 1);
    expect(_count(reg, 'final ios = reportUaIsIos(userAgent);'), 1);
    expect(_count(reg, 'final android = reportUaIsAndroid(userAgent);'), 1);
  });

  test('deep link: one builder, one use; validator one def one call', () {
    final reg = _report();
    expect(
        _count(reg, 'String buildJoinDeepLink(String hostIp, int port) =>'),
        1);
    expect(_count(reg, 'buildJoinDeepLink(hostIp, sessionPort)'), 1);
    expect(_count(reg, 'String? joinLinkIp('), 1);
    final main = File('lib/main.dart').readAsStringSync();
    expect(_count(main, 'joinLinkIp(await NativeBridge.takePendingJoinLink())'),
        1);
  });

  test('page literals: title twice (same sentence), the rest once', () {
    final reg = _report();
    expect(_count(reg, '你的号码'), 2);
    expect(_count(reg, '<div class="num">'), 1);
    expect(_count(reg, '<div class="ip">'), 1);
    expect(_count(reg, '把这个号码告诉对方。'), 1);
    expect(_count(reg, 'iPhone 暂时只能查看号码，还不能被协助（需要安卓版 TuxunAssist）。'),
        1);
    expect(_count(reg, '在 TuxunAssist 中打开'), 1);
  });

  test('number fallback is a bare question mark', () {
    final reg = _report();
    expect(_count(reg, "final number = tail == null ? '?' : '\$tail';"), 1);
  });
}
