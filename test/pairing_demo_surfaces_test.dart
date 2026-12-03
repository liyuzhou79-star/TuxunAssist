// v0.6.286 third-order cross-surface pass #79: the
// pairing demo page is a self-test tool, not a real
// pairing flow. Two cards: my code (code + countdown
// + expired face + five action buttons) and verify a
// code (field + verify button + result line + hint).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _file() => File('lib/main.dart').readAsStringSync();

int _count(String needle) => needle.allMatches(_file()).length;

void main() {
  test('two cards, one title each', () {
    expect(_count("Text('我的配对码'"), 1);
    expect(_count("Text('输入对方的配对码'"), 1);
    // Twice in main.dart: the home row (#78) + this page's AppBar.
    expect(_count("Text('本机配对演示')"), 2);
  });

  test('five action buttons, one label each', () {
    expect(_count("label: const Text('重新生成')"), 1);
    expect(_count("label: const Text('复制')"), 1);
    expect(_count("label: const Text('分享')"), 1);
    expect(_count("label: const Text('大字')"), 1);
    expect(_count("label: const Text('朗读')"), 1);
    expect(_count('PairingCountdown('), 1);
    // One wording, two uses: the expired face + the verify
    // 'expired' outcome below.
    expect(_count('配对码已失效，请重新生成。'), 2);
  });

  test('verify half: one field, one button, one hint', () {
    expect(_count("child: const Text('验证')"), 1);
    expect(_count('本机演示：输入上面的码试一次。'), 1);
    expect(_count('密钥指纹：\$_fingerprint'), 1);
  });

  test('five verify outcomes, one wording each', () {
    expect(_count("'ok' => '配对码正确。'"), 1);
    expect(_count("'wrong' => '配对码不对，还可尝试"), 1);
    expect(_count("'locked' => '错误次数太多，这个配对码已锁定，请重新生成。'"), 1);
    expect(_count("'used' => '这个码已用过，请重新生成。'"), 1);
  });
}
