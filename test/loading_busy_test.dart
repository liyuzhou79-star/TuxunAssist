// Loading & busy indication set pass pins (v0.6.178).
//
// Two rulings are pinned:
//  1. The permissions page gates its body on the first refresh:
//     its status fields default to the not-granted face, so an
//     ungated first frame asserts false facts. The gate face and
//     the finally backstop (a failed read falls through to the
//     default rows instead of spinning forever) must stay.
//  2. The file-send peer-confirm wait (up to 60 s) shows the
//     connect button's busy face on both session pages — a small
//     spinner (and the waiting label where the surface has room
//     for text) — not just a greyed button.
// The progress-indicator census is pinned per file so a new
// spinner lands as a deliberate, counted act.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

int _count(String haystack, String needle) => haystack.split(needle).length - 1;

void main() {
  final mainDart = File('lib/main.dart').readAsStringSync();
  final session = File('lib/session_pages.dart').readAsStringSync();
  final ring = File('lib/countdown_ring.dart').readAsStringSync();

  test('progress indicator census per file', () {
    expect(_count(ring, 'CircularProgressIndicator('), 1,
        reason: 'the countdown ring is the one determinate arc');
    expect(_count(mainDart, 'CircularProgressIndicator('), 1,
        reason: 'main.dart carries only the permissions gate face');
    expect(_count(session, 'CircularProgressIndicator('), 4,
        reason: 'connect button + scanner placeholder + the two file-send '
            'busy faces; a new spinner must update this census '
            'deliberately');
  });

  test('permissions page gates its first frame on the first refresh', () {
    expect(mainDart.contains('bool _loaded = false;'), isTrue);
    expect(mainDart.contains('正在检查权限…'), isTrue,
        reason: 'the gate face mirrors the scanner placeholder wording');
    expect(_count(mainDart, '_loaded = true'), 2,
        reason: 'set once in the refresh setState and once in the finally '
            'backstop, so a failed read cannot spin forever');
  });

  test('file-send busy face on both session surfaces', () {
    // Shortened in v0.6.315 so the busy row still fits one
    // line; the spinner already says "waiting".
    expect(_count(session, '等确认'), 1,
        reason: 'the assisted-side button swaps its label while busy');
    expect(_count(session, 'strokeWidth: 2.5'), 3,
        reason: 'the small-spinner vocabulary appears exactly at the '
            'connect button and the two file-send busy faces');
  });
}
