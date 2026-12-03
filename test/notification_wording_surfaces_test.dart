// v0.6.337 third-order cross-surface pass #125: the '通知'
// wording — 5 occurrences. Notification means only the system
// notification shade and the persistent notification: the bar
// at the top of the phone, and the entry that stays there while
// sharing. It never swaps with '提示' (in-app text). The one
// sentence carrying both words is the settings subtitle, which
// says this permission covers session prompts and the stop
// notification alike.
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
  test('total: 5 通知 across the library', () {
    expect(_count(_lib(), '通知'), 5);
  });

  test('settings row: title and subtitle, once each', () {
    final src = _lib();
    expect(_count(src, "title: '通知'"), 1);
    expect(_count(src, '会话提示和停止通知。'), 1);
  });

  test('diagnostics line and banner hint: once each', () {
    final src = _lib();
    expect(_count(src, '通知：'), 1);
    expect(_count(src, '通知栏有“停止共享”，随时可断开。'), 1);
  });

  test('about page bullet: once', () {
    expect(
      _count(_lib(), '共享时有常驻通知，被协助的一方随时可以断开。'),
      1,
    );
  });
}
