// v0.6.324 third-order cross-surface pass #111: share entries —
// 7 '分享' across the library: 3 button labels, 3 icon tooltips,
// 1 comment mention. Every share goes through one of two bridge
// doors (shareText, shareFile), one definition each. History text
// has a single source (historyShareText, #100); the pairing-code
// sentence is written 3 times — the host _shareCode ternary holds
// two branches of the same sentence (with/without the IP suffix)
// plus the demo page's copy — and is pinned as the one exception.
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
  test('total: 7 分享 = 3 labels + 3 tooltips + 1 comment', () {
    final src = _lib();
    expect(_count(src, '分享'), 7);
    expect(_count(src, "label: const Text('分享')"), 3);
    expect(_count(src, "tooltip: '分享文件'"), 1);
    expect(_count(src, "tooltip: '分享记录'"), 2);
    expect(_count(src, 'matching 复制/分享/大字/朗读'), 1);
  });

  test('two bridge doors, one definition each', () {
    final src = _lib();
    expect(_count(src, 'static Future<void> shareText'), 1);
    expect(_count(src, 'static Future<bool> shareFile'), 1);
    expect(_count(src, 'shareText'), 7);
    expect(_count(src, 'shareFile'), 3);
  });

  test('history: one text source, two callers', () {
    final src = _lib();
    expect(_count(src, 'String historyShareText('), 1);
    expect(_count(src, 'historyShareText'), 5);
    expect(_count(src, 'Future<void> _shareHistory()'), 1);
    expect(_count(src, 'Future<void> _shareGuestHistory()'), 1);
    expect(_count(src, 'historyShareText(_hostHistory)'), 1);
    expect(_count(src, 'historyShareText(_guestHistory)'), 1);
  });

  test('code: two _shareCode definitions, one sentence three times', () {
    final src = _lib();
    expect(_count(src, 'void _shareCode()'), 2);
    expect(_count(src, '_shareCode'), 4);
    expect(_count(src, 'TuxunAssist 配对码 '), 3);
    expect(_count(src, '，5 分钟内有效'), 3);
    expect(_count(src, '，地址 \$ip'), 1);
  });

  test('received cards share the thing itself', () {
    final src = _lib();
    expect(_count(src, 'NativeBridge.shareText(text)'), 1);
    expect(_count(src, 'NativeBridge.shareFile(_receivedFilePath!)'), 1);
  });
}
