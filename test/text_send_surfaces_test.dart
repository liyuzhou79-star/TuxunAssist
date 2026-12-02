// v0.6.268 third-order cross-surface pass #61: the in-session
// text pipeline — one prompt function called by both pages'
// _sendText, one wire type written once per side and dispatched
// once per side, one receive assignment per side (the 500
// grapheme cap itself is pass #19, not re-pinned here). The
// button gates deliberately differ: the host button is ungated,
// the controller button hangs on _controlsLive.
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
  test('one prompt function, two calls', () {
    expect(_count('_promptOutgoingText('), 3);
    expect(_count('Future<String?> _promptOutgoingText('), 1);
    expect(_count('发文字给对方'), 1);
  });

  test('one wire type, written once and dispatched once per side', () {
    expect(_count("'t': 'text'"), 2);
    expect(_count("msg['t'] == 'text'"), 2);
  });

  test('one receive assignment per side; gates deliberately differ', () {
    expect(_count('_receivedText = truncateTextMessage(t)'), 2);
    expect(_count('String? _receivedText;'), 2);
    expect(_count('onPressed: _sendText,'), 1);
    expect(_count('onPressed: _controlsLive ? _sendText : null,'), 1);
  });
}
