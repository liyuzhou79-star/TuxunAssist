// v0.6.319 third-order cross-surface pass #106: the input-field
// prompt wording — 11 literals across 10 TextFields on 6 surfaces:
// 8 labelText + 3 hintText. Every field carries a prompt; there is
// no bare field, no TextFormField, no CupertinoTextField. Two pairs
// are deliberate: 'PIN' ×2 (settings enter-PIN dialog + app lock
// gate, both "type your PIN to unlock") and '6 位配对码' ×2 (join
// page + demo page, both 6-digit code entry). Every other sentence
// appears exactly once. The device-name field is the only one with
// both a label and a hint (its hint interpolates the system name).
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
  test('totals: 8 labelText, 3 hintText across the library', () {
    final src = _lib();
    expect(_count(src, 'labelText:'), 8);
    expect(_count(src, 'hintText:'), 3);
  });

  test('no bare field: 10 TextFields, 10 InputDecorations, no other kinds',
      () {
    final src = _lib();
    expect(_count(src, 'TextField('), 10);
    expect(_count(src, 'InputDecoration('), 10);
    expect(_count(src, 'TextFormField('), 0);
    expect(_count(src, 'CupertinoTextField'), 0);
  });

  test('PIN pair: one label in the settings dialog, one in the lock gate',
      () {
    final settings = File('lib/settings_page.dart').readAsStringSync();
    final gate = File('lib/app_lock_gate.dart').readAsStringSync();
    expect(_count(_lib(), "labelText: 'PIN'"), 2);
    expect(_count(settings, "labelText: 'PIN'"), 1);
    expect(_count(gate, "labelText: 'PIN'"), 1);
  });

  test('pairing-code pair: one label on the join page, one on the demo page',
      () {
    final pages = File('lib/session_pages.dart').readAsStringSync();
    final main = File('lib/main.dart').readAsStringSync();
    expect(_count(_lib(), "labelText: '6 位配对码'"), 2);
    expect(_count(pages, "labelText: '6 位配对码'"), 1);
    expect(_count(main, "labelText: '6 位配对码'"), 1);
  });

  test('every other prompt sentence appears exactly once', () {
    final src = _lib();
    expect(_count(src, "labelText: '新 PIN（4–6 位）'"), 1);
    expect(_count(src, "labelText: '再输一次'"), 1);
    expect(_count(src, "labelText: '名称'"), 1);
    expect(_count(src, '留空则用系统名（'), 1);
    expect(_count(src, "hintText: '输入要发的文字'"), 1);
    expect(_count(src, "hintText: '比如：妈妈的手机'"), 1);
    expect(_count(src, "labelText: '对方地址（如 192.168.1.23）'"), 1);
  });
}
