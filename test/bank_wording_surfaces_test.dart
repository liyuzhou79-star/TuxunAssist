// v0.6.363 third-order cross-surface pass #150: the '银行'
// wording — 9 occurrences, one meaning: payment/banking apps
// that trigger the automatic black-screen pause. Six are the
// bank names in the sensitive-list comments; three are
// user-visible lines (hidden-apps page once, fraud page twice).
// The pause face itself says '敏感应用', not '银行' — the bank
// is the trigger, the sensitive app is the pause wording.
// Most occurrences were already pinned by hidden_apps page and
// fraud page; this pass pins the total and the group counts only.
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
  test('total: 9 银行 across the library', () {
    expect(_count(_lib(), '银行'), 9);
  });

  test('six bank names in the sensitive list', () {
    final src = _lib();
    expect(_count(src, '工商银行'), 1);
    expect(_count(src, '建设银行'), 1);
    expect(_count(src, '招商银行'), 1);
    expect(_count(src, '交通银行'), 1);
    expect(_count(src, '邮储银行'), 1);
    expect(_count(src, '中国银行'), 1);
  });

  test('three user-visible lines', () {
    final src = _lib();
    expect(_count(src, '支付、银行类应用一直不可见，不用加。'), 1);
    expect(_count(src, '银行、警察、客服不会让您装协助软件看屏幕'), 1);
    expect(_count(src, '不要打开银行和支付软件'), 1);
  });
}
