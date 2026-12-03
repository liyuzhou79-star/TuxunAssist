// v0.6.285 third-order cross-surface pass #78: the
// home page's secondary-entries card holds four rows
// (permissions check, pairing demo, about, settings).
// Each row's title is the same wording as the AppBar
// title of the page it opens; each row carries one
// leading icon and one trailing chevron.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n');

String _main() => File('lib/main.dart').readAsStringSync();

int _count(String needle) => needle.allMatches(_lib()).length;

void main() {
  test('four rows, each title twice (row + destination title)', () {
    expect(_count("title: const Text('权限检查')"), 2);
    expect(_count("title: const Text('本机配对演示')"), 2);
    expect(_count("title: const Text('关于')"), 2);
    expect(_count("title: const Text('设置')"), 2);
  });

  test('each row carries its own leading icon, once', () {
    expect(_count('leading: const Icon(Icons.verified_user)'), 1);
    expect(_count('leading: const Icon(Icons.pin)'), 1);
    expect(_count('leading: const Icon(Icons.info_outline)'), 1);
    expect(_count('leading: const Icon(Icons.settings)'), 1);
  });

  test('four chevrons inside the group card region', () {
    final lines = _main().split('\n');
    // Content-anchored, not line-anchored (v0.6.280's lesson):
    // from the first row's title to just past the last row.
    final start = lines.indexWhere((l) => l.contains("Text('权限检查')"));
    final end = lines.indexWhere((l) => l.contains("Text('设置')"));
    final region = lines.sublist(start, end + 3).join('\n');
    expect('trailing: const Icon(Icons.chevron_right)'
        .allMatches(region)
        .length, 4);
    expect('onTap: () => _guardedNav(() async {'
        .allMatches(region)
        .length, 4);
  });
}
