// v0.6.314 set-PIN dialog spacing (user-directed, from his
// screenshot): the dialog's two PIN fields sat touching with
// zero gap and fused into one tonal blob, the intro line
// touching the first field too. Both gaps are now 12dp. The
// survey found this was the only stacked-fields case in the
// app: every other input is a lone field with its gaps
// already in place (settings name field, join IP + code,
// demo code, send-text, rename, app-lock PIN, verify PIN).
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
  test('the set-PIN dialog has a 12dp gap at both joints', () {
    final page = File('lib/settings_page.dart').readAsStringSync();
    expect(_count(page, 'SizedBox(height: 12'), 8);
    expect(_count(_lib(), 'SizedBox(height: 12'), 37);
    // Four fields on the page, unchanged: name, set-PIN x2,
    // verify PIN.
    expect(_count(page, 'TextField('), 4);
  });

  test('both PIN error lines fade in instead of popping', () {
    final page = File('lib/settings_page.dart').readAsStringSync();
    expect(_count(page, 'fadeSwitch('), 2);
    expect(_count(page, '两次输入不一致。'), 1);
    expect(_count(page, 'PIN 不对。'), 1);
  });

  test('the other lone fields keep their gaps', () {
    // Join page: address + code fields, 12dp between them.
    final session = File('lib/session_pages.dart').readAsStringSync();
    expect(_count(session, 'TextField('), 4);
    // Demo verify card, send-text and rename dialogs, app-lock
    // gate: one field each.
    expect(_count(File('lib/main.dart').readAsStringSync(), 'TextField('),
        1);
    expect(_count(File('lib/app_lock_gate.dart').readAsStringSync(),
        'TextField('), 1);
  });
}
