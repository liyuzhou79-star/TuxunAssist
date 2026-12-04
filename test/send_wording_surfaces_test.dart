// v0.6.358 third-order cross-surface pass #145: the '发送'
// wording — 6 occurrences, three meanings: sending text or a
// file to the peer, the diagnostics test-click, and the
// shared-frame counter. Two spots were unpinned before this
// pass (the diagnostics success branch and its button); the
// other four were already pinned by failure, dialog_buttons,
// file/snackbar, and share/host_session_top.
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
  test('total: 6 发送 across the library', () {
    expect(_count(_lib(), '发送'), 6);
  });

  test('diagnostics test-click: both branches and the button', () {
    final src = _lib();
    expect(_count(src, '测试点击已发送。'), 1);
    expect(_count(src, '测试点击发送失败。'), 1);
    expect(_count(src, '发送测试点击'), 1);
  });

  test('peer send and frame counter, once each', () {
    final src = _lib();
    expect(_count(src, '文件已发送。'), 1);
    expect(_count(src, '共享中，已发送'), 1);
  });
}
