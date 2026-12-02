// v0.6.235 third-order cross-surface pass #28: in
// the scan-report flow (v0.6.204), the tail number
// the visitor reads out and the IP the host records
// are the same fact. The visitor IP is taken ONCE
// from the connection itself, and that one string
// feeds the page's full-address display, the
// onVisit report to the host, and the reportTail
// derivation; the host's own display re-derives the
// tail from the recorded IP with the same function.
// There is no second copy of the tail anywhere, and
// no query parameter can claim an address — the
// only parameter read is the access token.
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
  test('one tail derivation, five uses on one line of flow', () {
    // Definition + join-completion guard + validity
    // guard + visitor page build + host display.
    expect(_count('reportTail('), 5);
    expect(_count('int? reportTail(String ip)'), 1);
  });

  test('the visitor address comes from the connection, once', () {
    expect(_count('connectionInfo?.remoteAddress'), 1);
    expect(_count('onVisit(visitorIp)'), 1);
  });

  test('the only query parameter read is the access token', () {
    final src = File('lib/scan_report.dart').readAsStringSync();
    expect("queryParameters['t']".allMatches(src).length, 1);
    expect('queryParameters'.allMatches(src).length, 1);
  });

  test('the page prints the same string it reports', () {
    final src = File('lib/scan_report.dart').readAsStringSync();
    expect('final tail = reportTail(visitorIp);'.allMatches(src).length, 1);
  });
}
