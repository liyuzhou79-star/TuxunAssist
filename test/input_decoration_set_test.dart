// v0.6.194 InputDecoration set pass: across the six text
// fields (v0.6.192 census), a label is a persistent identity
// and a hint is a one-off filling guide, and the two never
// trade roles. Labels sit on the four fields whose identity
// must stay visible while filled — the address field (its
// label even carries the format example), the pairing-code
// twins, and the device-name field. Hints sit on the three
// dialog one-offs whose title already names them (in-session
// text, rename alias) plus the device name, which is the
// only double-decorated field: its dynamic hint names the
// system-name fallback for the empty case. No field carries
// an in-field icon, affix, error or helper — validation copy
// lives in page message lines (v0.6.177), never in-field.
// This ledger pins the census so a new field's label/hint
// assignment fails here first. (Needles carry the parameter
// colon so doc-comment mentions cannot pollute the count;
// the theme's InputDecorationTheme is a different type and
// is not matched by the InputDecoration( needle.)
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
  test('one decoration per field, ten fields', () {
    expect(_count('InputDecoration('), 10);
  });

  test('labels are the identity four plus the PIN four', () {
    expect(_count('labelText:'), 8);
    expect(_count("labelText: '6 位配对码'"), 2);
    expect(_count("labelText: '对方地址（如 192.168.1.23）'"), 1);
    expect(_count("labelText: '名称'"), 1);
    // The app lock's PIN family (v0.6.207).
    expect(_count("labelText: 'PIN'"), 2);
    expect(_count("labelText: '新 PIN（4–6 位）'"), 1);
    expect(_count("labelText: '再输一次'"), 1);
  });

  test('hints are the guide three', () {
    expect(_count('hintText:'), 3);
    expect(_count("hintText: '输入要发的文字'"), 1);
    expect(_count("hintText: '比如：妈妈的手机'"), 1);
  });

  test('no in-field icon, affix, error or helper exists', () {
    expect(_count('prefixIcon'), 0);
    expect(_count('suffixIcon'), 0);
    expect(_count('prefixText'), 0);
    expect(_count('suffixText'), 0);
    expect(_count('errorText'), 0);
    expect(_count('helperText'), 0);
  });
}
