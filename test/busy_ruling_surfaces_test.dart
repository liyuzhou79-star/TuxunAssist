// v0.6.264 third-order cross-surface pass #57: a
// fresh pairing request arriving while the host is
// busy is refused by ONE pure ruling
// (hostBusyForNewRequest — pending or in-session)
// called at the single request-path entrance, and
// the refusal's status wording comes from ONE
// paired function (hostRejectStatusText) called at
// that same refusal point. Ruling and wording are
// a pair: no second place decides busyness, and no
// refusal renders a wording from anywhere else.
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
  test('one busy ruling, one call', () {
    expect(_count('hostBusyForNewRequest('), 2);
    expect(_count('bool hostBusyForNewRequest('), 1);
  });

  test('one reject wording, one call', () {
    expect(_count('hostRejectStatusText('), 2);
    expect(_count('String hostRejectStatusText('), 1);
  });

  test('both live with their single consumer in the request path', () {
    final src = File('lib/lan_session.dart').readAsStringSync();
    expect('hostBusyForNewRequest('.allMatches(src).length, 1);
    expect('hostRejectStatusText('.allMatches(src).length, 1);
  });
}
