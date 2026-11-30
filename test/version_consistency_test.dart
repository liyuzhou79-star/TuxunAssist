import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The version lives in two places (v0.6.75): pubspec.yaml
/// drives the build and the release, while kAppVersion in
/// lib/main.dart is what the About page and the diagnostics
/// text show. Both are written by hand on every version
/// bump, and they HAVE drifted before — v0.6.7–v0.6.10
/// showed '0.6.6' in About until v0.6.11 fixed it. This
/// test turns that whole class into a red test at push
/// time. It reads the files from the package root, which
/// is the working directory of both the local and the CI
/// `flutter test` steps.
void main() {
  test('pubspec version and kAppVersion agree', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final pubMatch = RegExp(
      r'^version:\s*(\d+\.\d+\.\d+)\+',
      multiLine: true,
    ).firstMatch(pubspec);
    expect(pubMatch, isNotNull, reason: 'pubspec.yaml has no version line');

    final mainDart = File('lib/main.dart').readAsStringSync();
    final appMatch = RegExp(
      r"kAppVersion\s*=\s*'(\d+\.\d+\.\d+)'",
    ).firstMatch(mainDart);
    expect(appMatch, isNotNull, reason: 'lib/main.dart has no kAppVersion');

    expect(
      appMatch!.group(1),
      pubMatch!.group(1),
      reason: 'About and diagnostics would show a different '
          'version than the release',
    );
  });
}
