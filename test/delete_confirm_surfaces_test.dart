// v0.6.297 third-order cross-surface pass #90: the three
// swipe-to-delete confirmations — two record deletes (host history
// and join history, same words, different handlers) and one recent
// device delete (its own wording, names the device). All three share
// the destructive confirm style (#74) and an undo action.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _hostRegion() {
  final src = File('lib/session_pages.dart').readAsStringSync();
  final start = src.indexOf('class _HostPageState');
  final end = src.indexOf('class JoinPage', start);
  return src.substring(start, end);
}

String _joinRegion() {
  final src = File('lib/session_pages.dart').readAsStringSync();
  final start = src.indexOf('class _JoinPageState');
  final end = src.indexOf('class _ScanOverlayPainter', start);
  return src.substring(start, end);
}

int _count(String region, String needle) =>
    needle.allMatches(region).length;

void main() {
  test('record delete dialogs: same words, one per history page', () {
    final lib = File('lib/session_pages.dart').readAsStringSync();
    expect(_count(lib, '删除这条协助记录？'), 2);
    expect(_count(lib, '只删这台手机上的这条记录。'), 2);
    expect(_count(_hostRegion(), '删除这条协助记录？'), 1);
    expect(_count(_joinRegion(), '删除这条协助记录？'), 1);
  });

  test('device delete dialog: its own wording, names the device', () {
    final lib = File('lib/session_pages.dart').readAsStringSync();
    expect(_count(lib, '删除这条设备记录？'), 1);
    expect(
        _count(lib, '只删这台手机上的「\${r.displayName}」记录。'), 1);
    expect(_count(_joinRegion(), '删除这条设备记录？'), 1);
  });

  test('after-delete snackbars: two kinds, all with undo', () {
    final lib = File('lib/session_pages.dart').readAsStringSync();
    expect(_count(lib, '已删除一条协助记录。'), 2);
    expect(_count(lib, '已删除「\${d.displayName}」。'), 1);
    expect(_count(lib, "label: '撤销'"), 3);
  });

  test('swipe-delete confirmations: exactly three, all via showM3Dialog',
      () {
    final lib = File('lib/session_pages.dart').readAsStringSync();
    expect(_count(lib, 'confirmDismiss: (_) => showM3Dialog<bool>'), 3);
  });
}
