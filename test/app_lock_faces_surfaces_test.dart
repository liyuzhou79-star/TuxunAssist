// v0.6.271 third-order cross-surface pass #64: the app-lock
// faces — one lock page and one settings row, each line once,
// two subtitle variants switched by the same _bioAvailable, and
// one PIN verifier (verifyPin, one definition, two calls: the
// lock-gate submit and the settings PIN dialog). The PIN length
// and storage rules are pass #25's pin_spec, not re-pinned here.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n');

int _count(String needle) => needle.allMatches(_lib()).length;

void main() {
  test('one PIN verifier, two calls', () {
    expect(_count('verifyPin('), 3);
    expect(_count('bool verifyPin('), 1);
  });

  test('lock-gate lines appear once each', () {
    expect(_count('TuxunAssist 已锁定'), 1);
    expect(_count('用指纹解锁'), 1);
    expect(_count('PIN 不对，再试一次。'), 1);
    expect(_count("child: const Text('解锁')"), 1);
  });

  test('settings row: one title, two subtitle variants, one dialog', () {
    expect(_count('应用锁'), 1);
    expect(_count('打开应用要先用指纹或 PIN 解锁。'), 1);
    expect(_count('打开应用要先用 PIN 解锁。'), 1);
    expect(_count('输入 PIN'), 1);
  });
}
