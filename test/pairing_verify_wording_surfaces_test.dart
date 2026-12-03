// v0.6.296 third-order cross-surface pass #89: the pairing-code
// verify vocabulary rendered twice — the demo page verifies locally
// and speaks to the owner; the join page renders the peer's reject
// reason and speaks to the requester. Five results map one-to-one;
// the remaining-attempts count is shown only on the demo side and
// never leaks to the peer.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _demoRegion() {
  final src = File('lib/main.dart').readAsStringSync();
  final start = src.indexOf('class _PairingPageState');
  final end = src.indexOf('class PermissionsPage', start);
  return src.substring(start, end);
}

String _joinRegion() {
  final src = File('lib/session_pages.dart').readAsStringSync();
  final start = src.indexOf('class _JoinPageState');
  final end = src.indexOf('class _ScanOverlayPainter', start);
  return src.substring(start, end);
}

String _rejectText() {
  final src = File('lib/session_pages.dart').readAsStringSync();
  final start = src.indexOf('String rejectText(String why) {');
  final end = src.indexOf('/// The big-QR dialog', start);
  return src.substring(start, end);
}

int _count(String region, String needle) =>
    needle.allMatches(region).length;

void main() {
  test('demo verify switch: five outcomes, one sentence each', () {
    final reg = _demoRegion();
    expect(_count(reg, '配对码正确。'), 1);
    expect(_count(reg, '配对码不对，还可尝试'), 1);
    expect(_count(reg, '错误次数太多，这个配对码已锁定，请重新生成。'), 1);
    expect(_count(reg, '这个码已用过，请重新生成。'), 1);
    expect(_count(reg, 'Text(_verifyMessage)'), 1);
  });

  test('demo expired sentence: switch branch + card banner, same wording',
      () {
    final reg = _demoRegion();
    expect(_count(reg, '配对码已失效，请重新生成。'), 2);
  });

  test('rejectText: six reasons + default, one definition one call', () {
    final fn = _rejectText();
    for (final c in ['code', 'locked', 'expired', 'used', 'user', 'busy']) {
      expect(_count(fn, "case '$c':"), 1);
    }
    expect(_count(fn, '连接被拒绝。'), 1);
    final lib = File('lib/session_pages.dart').readAsStringSync();
    expect(_count(lib, 'rejectText('), 2);
  });

  test('asymmetry: attempts shown only on the demo side', () {
    expect(_count(_joinRegion(), '还可尝试'), 0);
    final lib = File('lib/session_pages.dart').readAsStringSync();
    expect(_count(lib, '配对码不对或已失效。'), 1);
    expect(_count(lib, '对方配对码已锁定，请对方重新生成。'), 1);
    expect(_count(lib, '配对码已过期，请对方重新生成。'), 1);
    expect(_count(lib, '这个配对码已经用过了，请对方重新生成。'), 1);
  });
}
