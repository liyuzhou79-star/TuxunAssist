// v0.6.265 third-order cross-surface pass #58: the
// join failure wording is ONE pure function with ONE
// consumer — connectFailureText decides by error type
// plus the phase the attempt died in, and the join
// page's single catch hands it the phase from one
// local flag that flips true only after the hello
// went out. No second place renders a join-failure
// wording from a literal, so the decision phase can
// never be blamed on the network.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n');

String _lanSession() =>
    File('lib/lan_session.dart').readAsStringSync();

String _sessionPages() =>
    File('lib/session_pages.dart').readAsStringSync();

int _count(String haystack, String needle) =>
    needle.allMatches(haystack).length;

void main() {
  test('one failure-wording function, one call', () {
    expect(_count(_lib(), 'connectFailureText('), 2);
    expect(_count(_lib(), 'String connectFailureText('), 1);
    expect(_count(_sessionPages(), '_message = connectFailureText('), 1);
  });

  test('all three wording branches live in that one function', () {
    final src = _lanSession();
    expect(_count(src, '对方没有回应：请让对方在请求卡上点“同意”，然后再试一次。'), 1);
    expect(_count(src, '对方已断开连接。'), 1);
    expect(_count(src, '连接失败：请确认两台手机在同一个局域网，对方正停留在“请求协助”页面。'), 1);
  });

  test('the phase comes from one flag flipped only after hello', () {
    final src = _sessionPages();
    expect(_count(src, 'awaitingDecision = true'), 1);
    // One flag, two consumers since v0.6.353: the diagnostics
    // record call and the wording call both read it.
    expect(_count(src, 'awaitingDecision: awaitingDecision'), 2);
  });
}
