// v0.6.192 input-behaviour set pass: the app has exactly six
// text fields (v0.6.189 census), and their keyboards are
// chosen by role. The address field rides TextInputType.url
// x1 (IP entry: digits + dot on the board, no IME suggestion
// interference); the pairing-code entry twins ride
// TextInputType.number x2 with the digitsOnly formatter
// (tabled since v0.5.7); the three free-text fields (in-
// session message, device rename, settings device name)
// carry no keyboardType and ride the framework default text
// keyboard, which is what natural-language names and
// messages want. Behaviour overrides are zero app-wide —
// textCapitalization, autocorrect, enableSuggestions and
// obscureText appear nowhere; in particular there is no
// password-style field anywhere, consistent with the
// no-account design. This ledger pins the census so a new
// field or a keyboard change fails here first.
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
  test('exactly six text fields, all plain TextField', () {
    expect(_count('TextField('), 6);
    expect(_count('TextFormField'), 0);
  });

  test('keyboards are the role-bound three', () {
    expect(_count('keyboardType'), 3);
    expect(_count('TextInputType.url'), 1);
    expect(_count('TextInputType.number'), 2);
    // No other TextInputType exists anywhere.
    expect(_count('TextInputType'), 3);
  });

  test('the code twins are the only formatted fields', () {
    expect(_count('inputFormatters'), 2);
    expect(_count('FilteringTextInputFormatter.digitsOnly'), 2);
  });

  test('no behaviour override exists anywhere', () {
    expect(_count('textCapitalization'), 0);
    expect(_count('autocorrect'), 0);
    expect(_count('enableSuggestions'), 0);
    expect(_count('obscureText'), 0);
  });
}
