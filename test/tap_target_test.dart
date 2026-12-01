import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// No widget in the app may use VisualDensity.compact
/// (v0.6.172). In this Flutter version the padded tap
/// target's floor is kMinInteractiveDimension (48dp)
/// PLUS the visual-density adjustment, and compact is
/// -2.0 per axis = -8dp: a compact IconButton's tap
/// target is 40dp, under the 48dp floor. Five card-
/// header IconButtons (received text/file close and
/// share, both history cards' share) carried the
/// override and were fixed in v0.6.172; this ledger
/// keeps them fixed. A future compact use — on any
/// widget, interactive or not — must first table its
/// hit-area arithmetic in the v0.6.172 INTERACTION.md
/// card. Same read-the-source pattern as
/// dialog_scroll_test; the working directory is the
/// package root in both the local and the CI
/// `flutter test` steps.
void main() {
  test('no VisualDensity.compact anywhere in lib', () {
    final libDir = Directory('lib');
    var scanned = 0;
    for (final entity in libDir.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      scanned++;
      final source = entity.readAsStringSync();
      expect(
        source.contains('VisualDensity.compact'),
        isFalse,
        reason: '${entity.path} uses VisualDensity.compact; '
            'table its tap-target arithmetic in the v0.6.172 '
            'INTERACTION.md card before re-adding it',
      );
    }
    expect(scanned, greaterThan(0),
        reason: 'the lib scan found no Dart files at all');
  });
}
