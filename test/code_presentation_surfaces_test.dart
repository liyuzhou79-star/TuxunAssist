// v0.6.287 third-order cross-surface pass #80: one
// pairing code is presented on four surfaces (demo
// page, host page, big-code dialog, big-QR dialog).
// The two code cards are built twice with the same
// five buttons; the two dialogs share one countdown
// text line; the expired sentence is one wording
// everywhere.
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
  test('two code cards, same five buttons', () {
    expect(_count("Text('我的配对码'"), 2);
    expect(_count('PairingCountdown('), 3);
    expect(_count("label: const Text('重新生成')"), 2);
    expect(_count("label: const Text('大字')"), 2);
    expect(_count("label: const Text('复制')"), 4);
    expect(_count("label: const Text('分享')"), 3);
    expect(_count("label: const Text('朗读')"), 3);
  });

  test('one expired sentence, five places', () {
    expect(_count('配对码已失效，请重新生成。'), 5);
  });

  test('one countdown text line, two dialogs', () {
    expect(
      _count("expired ? '配对码已失效，请重新生成。' : '还剩 \$_left 秒'"),
      2,
    );
  });
}
