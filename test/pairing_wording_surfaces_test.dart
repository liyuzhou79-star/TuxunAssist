// v0.6.401 third-order cross-surface pass #188: the bare '配对'
// wording — 41 occurrences in three groups: the pairing code x34,
// the pairing QR code x5, the on-device pairing demo x2. The 41
// were only ever piecemeal-pinned by earlier passes (pairing_code,
// pairing_demo, pairing_verify, code_share); no total census
// existed before. This pass pins only the total and the three-way
// split. Note: '6 位配对码' is x3 — two labels plus one sentence
// ('请填写对方的地址和 6 位配对码。').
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
  test('total: 41 配对 across the library', () {
    expect(_count(_lib(), '配对'), 41);
  });

  test('split: pairing code x34, QR code x5, demo x2', () {
    final src = _lib();
    expect(_count(src, '配对码'), 34);
    expect(_count(src, '配对二维码'), 5);
    expect(_count(src, '本机配对演示'), 2);
  });

  test('repeated sentences: expired x5, copied x3', () {
    final src = _lib();
    expect(_count(src, '配对码已失效，请重新生成。'), 5);
    expect(_count(src, '配对码已复制。'), 3);
  });

  test('titles and labels: my code x2, 6-digit label x3, picked-device x2', () {
    final src = _lib();
    expect(_count(src, '我的配对码'), 2);
    expect(_count(src, '6 位配对码'), 3);
    expect(_count(src, '已选设备，输入配对码即可。'), 2);
  });
}
