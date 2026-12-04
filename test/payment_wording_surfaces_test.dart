// v0.6.370 third-order cross-surface pass #157: the '支付'
// wording — 5 occurrences, one meaning: a payment-type
// app or screen that triggers the automatic black-screen
// pause. All five were already pinned by hidden_apps (the
// hidden-apps note), fraud page (#150, the two anti-fraud
// lines), and pause/about_page (the about line); the
// Alipay comment is a package-name note — this pass pins
// the total and the group counts only.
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
  test('total: 5 支付 across the library', () {
    expect(_count(_lib(), '支付'), 5);
  });

  test('comment and hidden-apps note: one each', () {
    final src = _lib();
    expect(_count(src, '支付宝'), 1);
    expect(_count(src, '支付、银行类应用一直不可见'), 1);
  });

  test('fraud page pair and about line: one each', () {
    final src = _lib();
    expect(_count(src, '银行和支付软件'), 1);
    expect(_count(src, '输密码、支付、锁屏'), 1);
    expect(_count(src, '输密码、支付等敏感画面'), 1);
  });
}
