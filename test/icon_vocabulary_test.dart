// v0.6.180 icon vocabulary set pass: one action, one icon family,
// and within the split families the filled form belongs to labelled
// buttons while the outlined form belongs to icon-only buttons, row
// leadings and empty/waiting faces. Read-the-source ledger in the
// dialog_labels_test style: the counts below ARE the census, so a
// future icon change has to update them deliberately.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

int _count(String name) {
  final pattern = RegExp('Icons\\.$name(?![_a-zA-Z])');
  var total = 0;
  for (final path in const [
    'lib/main.dart',
    'lib/session_pages.dart',
    'lib/settings_page.dart',
    'lib/countdown_ring.dart',
  ]) {
    total += pattern.allMatches(File(path).readAsStringSync()).length;
  }
  return total;
}

void main() {
  test('split families follow the labelled/icon-only division', () {
    // Share: filled on the three labelled rows (two pairing rows and
    // the received-text row), outlined on the three icon-only buttons
    // (received-file card, both history cards).
    expect(_count('share'), 3);
    expect(_count('share_outlined'), 3);
    // Copy: filled on the four labelled surfaces (two pairing rows,
    // the big-code dialog, the received-text row), outlined on the
    // one row leading (diagnostics tile).
    expect(_count('content_copy'), 4);
    expect(_count('content_copy_outlined'), 1);
    // History: filled card titles, outlined empty faces.
    expect(_count('history'), 2);
    expect(_count('history_outlined'), 2);
    // Screen share: filled permissions card title, outlined waiting
    // placeholder. Visibility: filled host banner, outlined settings
    // row leading.
    expect(_count('screen_share'), 1);
    expect(_count('screen_share_outlined'), 1);
    expect(_count('visibility'), 1);
    expect(_count('visibility_outlined'), 1);
  });

  test('the repaired labelled buttons carry the filled form', () {
    // Read-aloud was outlined in all three labelled buttons; the
    // rebroadcast button was the only outlined campaign. Both are
    // filled now and the outlined forms are gone entirely.
    expect(_count('volume_up'), 3);
    expect(_count('volume_up_outlined'), 0);
    expect(_count('campaign'), 1);
    expect(_count('campaign_outlined'), 0);
    // Send-text: the labelled banner button is filled; the two
    // icon-only/concept faces (controller app bar, received-text
    // card header) stay outlined.
    expect(_count('chat_bubble'), 1);
    expect(_count('chat_bubble_outline'), 2);
  });

  test('disconnect speaks with one icon everywhere', () {
    // The controller app bar used call_end while both labelled
    // disconnect buttons used stop_circle — the same page carried
    // both. stop_circle is the single family now. The host
    // banner carries two of the four sites since v0.6.205 —
    // the same 断开连接 button in its filled (live) and
    // outlined (owner-paused) faces, never shown together.
    expect(_count('stop_circle'), 4);
    expect(_count('call_end'), 0);
    // Swipe-to-delete backgrounds are uniformly delete_outline.
    expect(_count('delete_outline'), 3);
  });
}
