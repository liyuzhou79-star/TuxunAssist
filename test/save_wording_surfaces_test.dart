// v0.6.346 third-order cross-surface pass #134: the '保存'
// wording — 8 occurrences. Save means only two things: the
// save action in settings (name card, keyboard done key),
// and a file's landing result (saved where, or failed).
// The two never swap jobs: '已保存。' appears exactly once
// (name card success); a landed file never says bare 已保存,
// it says '已保存到应用文件夹' — with the destination.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n');

String _file(String name) => File('lib/$name').readAsStringSync();

int _count(String region, String needle) =>
    needle.allMatches(region).length;

void main() {
  test('total: 8 保存 across the library', () {
    expect(_count(_lib(), '保存'), 8);
  });

  test('name card: two save buttons, one success line, one path rule', () {
    final settings = _file('settings_page.dart');
    expect(_count(settings, '保存'), 4);
    expect(_count(settings, "const Text('保存')"), 2);
    expect(_count(settings, '已保存。'), 1);
    expect(_count(settings, 'one save path'), 1);
  });

  test('keyboard done key: comment and button say the same thing', () {
    final session = _file('session_pages.dart');
    expect(_count(session, '保存'), 4);
    expect(
      _count(session, "The keyboard's done key is the 保存 button"),
      1,
    );
    expect(_count(session, "const Text('保存')"), 1);
  });

  test('file landing: one success with destination, one bare failure', () {
    final src = _lib();
    expect(_count(src, '已保存到应用文件夹'), 1);
    expect(_count(src, '文件保存失败。'), 1);
  });
}
