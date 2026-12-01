import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The focus/keyboard census is pinned (v0.6.175).
/// Six text fields exist in the app, and their
/// contracts were tabled as one set: every field's
/// controller is disposed; exactly one explicit
/// FocusNode exists (the join page's code field,
/// disposed with its page); autofocus belongs only
/// to the two dialogs whose whole purpose is
/// typing; and five of the six fields declare a
/// textInputAction — the join address (next into
/// the code field), both code fields (go submits),
/// and, since this version, the rename dialog and
/// the settings device-name field (done submits,
/// the same landing as their save buttons). The
/// one field without an action is the multi-line
/// text composer, where Enter is a newline by
/// design. A new field, or a changed contract,
/// must be tabled in the v0.6.175 INTERACTION.md
/// card first; this test is what notices. Same
/// read-the-source pattern as dialog_scroll_test;
/// the working directory is the package root in
/// both the local and the CI `flutter test` steps.
void main() {
  test('text-field census matches the v0.6.175 ledger', () {
    var fields = 0, actions = 0, autofocus = 0, focusNodes = 0;
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final source = entity.readAsStringSync();
      fields += 'TextField('.allMatches(source).length;
      actions += 'textInputAction:'.allMatches(source).length;
      autofocus += 'autofocus: true'.allMatches(source).length;
      focusNodes += 'FocusNode()'.allMatches(source).length;
    }
    expect(fields, 10,
        reason: 'a text field appeared or vanished; table its '
            'focus/keyboard contract in the v0.6.175 card '
            '(the app lock added four PIN fields in v0.6.207: '
            'lock face, set-PIN pair, verify — none autofocus, '
            'no explicit nodes, the lock face submits via '
            'onSubmitted instead of an action key)');
    expect(actions, 5,
        reason: 'the textInputAction census drifted; the only '
            'field without one may be the multi-line composer');
    expect(autofocus, 2,
        reason: 'autofocus belongs to the two typing dialogs only');
    expect(focusNodes, 1,
        reason: 'exactly one explicit FocusNode is owned '
            '(the join code field) and it is disposed');
  });
}
