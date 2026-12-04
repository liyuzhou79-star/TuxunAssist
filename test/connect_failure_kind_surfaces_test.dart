// v0.6.353 connect-failure triage: the three new connect-phase sentences
// live in the one connectFailureText, the dead-listener warning sits right
// under the host code, and the diagnostics snapshot carries the last
// failure kind. One function, one call site, one record call.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n');

int _count(String haystack, String needle) =>
    needle.allMatches(haystack).length;

void main() {
  test('three triage sentences, one each, in the one function', () {
    final src = File('lib/lan_session.dart').readAsStringSync();
    expect(
        _count(src,
            '对方那台手机没在监听：它可能已经离开了“请求协助”页面，或者那页的监听没起来。让对方回到那页、看一眼有没有报监听没启动，再试一次。'),
        1);
    expect(
        _count(src,
            '连接超时：网络把连接拦住了。先确认两台手机连的是同一个 Wi-Fi（别一个 2.4G、一个 5G，也别一台走了移动数据），再让对方回到“请求协助”页重试。'),
        1);
    expect(
        _count(src,
            '找不到对方那台手机：地址可能变了，或者两台不在同一个网。让对方回到“请求协助”页，点「重新搜索」，按新搜到的地址再连。'),
        1);
  });

  test('one function, one call, one record', () {
    expect(_count(_lib(), 'connectFailureText('), 2);
    expect(_count(_lib(), 'String connectFailureText('), 1);
    expect(_count(_lib(), 'LastConnectFailure.record('), 1);
    expect(_count(_lib(), 'connectErrorCode:'), 2);
  });

  test('dead-listener warning under the host code', () {
    final src = File('lib/session_pages.dart').readAsStringSync();
    expect(
        _count(src, '监听没起来，这个码现在连不上，先点下面的「重新开启监听」。'),
        1);
  });

  test('diagnostics carries the last failure kind', () {
    final src = File('lib/settings_page.dart').readAsStringSync();
    expect(_count(src, '上次连接失败：'), 1);
    expect(_count(src, 'LastConnectFailure.label'), 1);
  });
}
