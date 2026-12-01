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
  test('exactly ten text fields, all plain TextField', () {
    // The app lock's four PIN fields joined in v0.6.207.
    expect(_count('TextField('), 10);
    expect(_count('TextFormField'), 0);
  });

  test('keyboards are the role-bound seven', () {
    expect(_count('keyboardType'), 7);
    expect(_count('TextInputType.url'), 1);
    expect(_count('TextInputType.number'), 6);
    // No other TextInputType exists anywhere.
    expect(_count('TextInputType'), 7);
  });

  test('the code twins and the PIN fields are the formatted fields', () {
    // Digits-only is the digit-secret family rule: the
    // pairing-code twins (v0.6.146) and the four PIN
    // fields (v0.6.207) — a PIN is digits by definition.
    expect(_count('inputFormatters'), 6);
    expect(_count('FilteringTextInputFormatter.digitsOnly'), 6);
  });

  test('no behaviour override exists anywhere', () {
    expect(_count('textCapitalization'), 0);
    expect(_count('autocorrect'), 0);
    expect(_count('enableSuggestions'), 0);
    // Masking exists only where a secret is typed: the
    // four PIN fields, always in the true form.
    expect(_count('obscureText'), 4);
    expect(_count('obscureText: true'), 4);
  });
}
