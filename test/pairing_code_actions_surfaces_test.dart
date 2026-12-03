// v0.6.317 user-directed capsule sweep, pairing pages: both pairing
// cards flowed their five action buttons through a centred Wrap
// (2+3 on a 392dp phone, 2+2+1 on a 360dp phone). Both now have
// two deliberate compact rows sharing one style. Read-the-source
// ledger in the theme_tokens_test style.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n');

String _file(String name) => File('lib/$name').readAsStringSync();

int _count(String needle, [String? haystack]) =>
    needle.allMatches(haystack ?? _lib()).length;

void main() {
  test('no pairing card wraps its action buttons any more', () {
    // session_pages has no Wrap left at all; main keeps four on
    // the permissions page (capture, accessibility, Shizuku,
    // Root grants) — none of them on a pairing card.
    expect(_count('Wrap(', _file('session_pages.dart')), 0);
    expect(_count('Wrap(', _file('main.dart')), 4);
  });

  test('one shared compact style serves both cards', () {
    expect(_count('const ButtonStyle kPairingActionStyle'), 1);
    // One definition + five buttons per card.
    expect(_count('kPairingActionStyle'), 11);
    expect(_count('style: kPairingActionStyle'), 10);
  });

  test('each card has two centred rows', () {
    expect(_count('MainAxisAlignment.center', _file('main.dart')), 2);
    // session_pages adds the host card's two rows to the one
    // pre-existing centred row (the join connect button's
    // spinner + 连接中… line).
    expect(_count('MainAxisAlignment.center', _file('session_pages.dart')),
        3);
  });
}
