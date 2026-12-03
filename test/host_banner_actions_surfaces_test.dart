// v0.6.315 user-directed capsule sweep, session pages: the host
// banner's three action buttons used a Wrap and orphaned 发文件
// onto a second row (373dp of buttons in 328dp of card). The
// banner now has one compact row while live and two deliberate
// rows while owner-paused. Read-the-source ledger in the
// theme_tokens_test style.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _src() => File('lib/session_pages.dart').readAsStringSync();

String _hostRegion() {
  final src = _src();
  final state = src.indexOf('class _HostSessionPageState');
  final build = src.indexOf('Widget build(BuildContext context) {', state);
  final end = src.indexOf('class ControllerSessionPage', state);
  return src.substring(build, end);
}

int _count(String needle, [String? haystack]) =>
    needle.allMatches(haystack ?? _src()).length;

void main() {
  test('banner actions are a compact row, not a wrapping Wrap', () {
    // The only Wrap left in the file is the pairing-code card's
    // four-button group, which genuinely cannot fit one row.
    expect(_count('Wrap('), 1);
    // One definition, four call sites (live + paused disconnect,
    // text, file).
    expect(_count('_bannerActionStyle'), 5);
    expect(_count('static const ButtonStyle _bannerActionStyle'), 1);
    // One definition, two call sites (live row, paused row).
    expect(_count('_hostBannerRow'), 3);
    expect(_count('Widget _hostBannerRow('), 1);
    // The busy label shortened so the busy row still fits one line.
    expect(_count('等确认', _hostRegion()), 1);
    expect(_count('等待对方确认…', _hostRegion()), 0);
  });

  test('banner labels keep their counts', () {
    expect(_count('恢复协助', _hostRegion()), 1);
    expect(_count("label: const Text('断开连接')", _hostRegion()), 2);
    expect(_count('发文字', _hostRegion()), 1);
    expect(_count('发文件', _hostRegion()), 1);
  });

  test('paused and live faces are keyed for the switch', () {
    final region = _hostRegion();
    // The pause chips use a bare ValueKey('paused'); the const
    // form is the banner's paused face alone.
    expect(_count("const ValueKey<String>('paused')", region), 1);
    expect(_count("ValueKey<String>('live')", region), 1);
  });
}
