// v0.6.227 third-order cross-surface pass #20: a
// peer-supplied file name passes through ONE
// sanitizer at ONE choke point (when the offer is
// handled). The sanitizer strips path components,
// falls back to 'file' for empty/dot names, and caps
// at 100 grapheme clusters — the same unit as the
// text cap. The single sanitized value is what the
// confirm dialog shows, what the file is saved
// under, and what the received-file card shows; the
// raw declared name never reaches any surface or the
// disk.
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
  test('one cap constant, one sanitizer, one entry', () {
    expect(_count('const int kMaxFileNameLength = 100;'), 1);
    // Definition + doc reference + two uses inside the
    // sanitizer.
    expect(_count('kMaxFileNameLength'), 4);
    // Definition + the single offer-handling call.
    expect(_count('sanitizeFileName('), 2);
  });

  test('the cap is applied in grapheme clusters', () {
    expect(_count('chars.take(kMaxFileNameLength)'), 1);
  });

  test('path stripping lives inside the sanitizer only', () {
    // The split-on-separator logic exists once; a
    // second site splitting a peer name would be a
    // second, possibly divergent, sanitizer.
    final src = File('lib/lan_session.dart').readAsStringSync();
    expect("split('/')".allMatches(src).length, 1);
  });

  test('the fallback name is a single literal', () {
    expect(_count("return 'file';"), 1);
  });
}
