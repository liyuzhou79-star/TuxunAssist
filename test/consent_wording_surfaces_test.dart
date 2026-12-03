// v0.6.326 third-order cross-surface pass #113: the '同意'
// wording — 10 occurrences. Consent is the anti-abuse core action:
// exactly one accept entry (the request card's 同意 button); every
// other occurrence either states the consequence, reports the
// outcome, or states the rule. '确认' is never the accept verb
// (its only Text button confirms a PIN entry); '允许' appears
// nowhere in the library.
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
  test('total: 10 同意 across the library', () {
    expect(_count(_lib(), '同意'), 10);
  });

  test('accept entry: one 同意 button on the request card', () {
    expect(_count(_lib(), "const Text('同意')"), 1);
  });

  test('request card body, prompt and waiting line: once each', () {
    final src = _lib();
    for (final s in [
      '「\${_pending!.deviceName}」想协助您，同意后能看您的屏幕并操作。',
      '收到协助请求，请确认是否同意。',
      '正在连接，等待对方点“同意”…',
    ]) {
      expect(_count(src, s), 1, reason: s);
    }
  });

  test('outcome sentences: verify result, no-response, start failure', () {
    final src = _lib();
    for (final s in [
      '对方没有同意这次协助。',
      '对方没有回应：请让对方在请求卡上点“同意”，然后再试一次。',
      '未同意或启动失败。',
    ]) {
      expect(_count(src, s), 1, reason: s);
    }
  });

  test('about page rules and code comment: once each', () {
    final src = _lib();
    for (final s in [
      '局域网同屏协助：双方同意后才能看屏幕、帮操作。',
      '每次共享都要系统弹窗同意，不能后台偷开。',
      'has to tap 同意.',
    ]) {
      expect(_count(src, s), 1, reason: s);
    }
  });

  test('no rival accept verb: 允许 nowhere, 确认 never an accept button', () {
    final src = _lib();
    expect(_count(src, '允许'), 0);
    expect(_count(src, "const Text('确认')"), 1);
  });
}
