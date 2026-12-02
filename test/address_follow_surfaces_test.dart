// v0.6.260 third-order cross-surface pass #53: a
// peer's LAN address can change (DHCP), so both
// the join page's standing pick and the reconnect
// path follow the device NAME to its fresh address
// through pure resolvers in lan_session.dart —
// each defined once and called at exactly one
// point. Neither resolver invents an address: an
// absent name yields null and the caller falls
// back or fails honestly. There is no third
// name-to-address lookup anywhere.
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
  test('one address resolver, one reconnect call site', () {
    expect(_count('resolveDiscoveredAddress('), 2);
    expect(
        _count('String? resolveDiscoveredAddress('), 1);
  });

  test('one pick-follow function, one call site', () {
    expect(_count('pickedAddressFollow('), 2);
    expect(_count('String? pickedAddressFollow('), 1);
  });

  test('both resolvers live in the pure layer', () {
    final src = File('lib/lan_session.dart').readAsStringSync();
    expect('resolveDiscoveredAddress('.allMatches(src).length, 1);
    expect('pickedAddressFollow('.allMatches(src).length, 1);
  });

}
