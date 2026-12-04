// v0.6.377 third-order cross-surface pass #164: the '号码'
// wording — 6 occurrences, one meaning: the number shown
// by the scan-to-report page. One was unpinned and is newly
// pinned by this pass: the just-scanned device line
// (session_pages:1960, '刚刚扫码的设备：…（号码 …）' with
// the reportTail interpolation). The rest were already
// pinned by scan_report, report_page, report_faces, peer,
// and camera tests (cross-checked, not re-pinned here
// except as census counts). Counts are occurrences; all six
// sit on separate lines.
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
  test('total: 6 号码 across the library', () {
    expect(_count(_lib(), '号码'), 6);
  });

  test('newly pinned: just-scanned device line', () {
    final src = _lib();
    expect(_count(src, '刚刚扫码的设备：'), 1);
    expect(_count(src, 'reportTail(_scannedIp!)'), 1);
  });

  test('report page: title, tip and iPhone note', () {
    final src = _lib();
    expect(_count(src, '你的号码'), 2);
    expect(_count(src, '把这个号码告诉对方。'), 1);
    expect(
        _count(src, 'iPhone 暂时只能查看号码，还不能被协助（需要安卓版 TuxunAssist）。'),
        1);
  });

  test('scan-report sentence on the host page', () {
    final src = _lib();
    expect(_count(src, '对方用自带相机扫一扫，就能看到他的号码。'), 1);
  });
}
