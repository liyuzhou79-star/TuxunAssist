// v0.6.310 third-order cross-surface pass #103: the copy actions —
// five Clipboard.setData call sites (one per entry), four '复制'
// button labels plus one '复制诊断信息' list-tile title, and the
// three fixed confirmation wordings (3+1+1). The three pairing-code
// copy buttons all disable at expiry; the received-text and
// diagnostics copies have no expiry guard. '复制' appears 13 times
// library-wide: 10 live strings plus 3 comment/doc mentions.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n');

int _count(String region, String needle) =>
    needle.allMatches(region).length;

void main() {
  test('five copy entries, one Clipboard.setData each', () {
    final src = _lib();
    expect(_count(src, 'Clipboard.setData'), 5);
    expect(_count(File('lib/countdown_ring.dart').readAsStringSync(),
        'Clipboard.setData'), 1);
    expect(_count(File('lib/main.dart').readAsStringSync(),
        'Clipboard.setData'), 1);
    expect(_count(File('lib/session_pages.dart').readAsStringSync(),
        'Clipboard.setData'), 2);
    expect(_count(File('lib/settings_page.dart').readAsStringSync(),
        'Clipboard.setData'), 1);
  });

  test('button label 复制 four times, diagnostics tile title once', () {
    final src = _lib();
    expect(_count(src, "label: const Text('复制')"), 4);
    expect(_count(src, "'复制诊断信息'"), 1);
    expect(_count(src, "'复制'"), 4);
  });

  test('confirmation wordings in three fixed forms: 3+1+1', () {
    final src = _lib();
    expect(_count(src, "'配对码已复制。'"), 3);
    expect(_count(src, "'已复制。'"), 1);
    expect(_count(src, "'诊断信息已复制。'"), 1);
  });

  test('expiry guards: three code copies disable, the rest never expire',
      () {
    final ring = File('lib/countdown_ring.dart').readAsStringSync();
    final main = File('lib/main.dart').readAsStringSync();
    final pages = File('lib/session_pages.dart').readAsStringSync();
    expect(_count(ring, 'expired ? null : _copy'), 1);
    expect(_count(main, 'expired || pairing == null ? null : _copyCode'),
        1);
    expect(_count(pages, 'expired || _pairing == null ? null : _copyCode'),
        1);
    expect(_count(_lib(), '复制'), 13);
  });
}
