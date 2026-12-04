// Standing version-identity guard (added v0.6.258
// after the v0.6.257 incident, restructured
// v0.6.259): that release shipped with a stale
// 0.6.256 identity because its prep bumps were
// lost in a restart window, and the consistency
// test cannot catch a both-stale pair (it only
// compares pubspec against kAppVersion). This
// file pins the CURRENT version literally; its
// literal is updated as part of every version
// bump and the file rides in every release's file
// list, so a lost or partial bump fails the local
// gate loudly instead of shipping.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the tree carries the intended version identity', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec.contains('version: 0.6.382+411'), isTrue);
    final main = File('lib/main.dart').readAsStringSync();
    expect(main.contains("kAppVersion = '0.6.382'"), isTrue);
  });
}
