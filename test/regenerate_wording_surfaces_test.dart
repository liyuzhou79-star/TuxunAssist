// v0.6.322 third-order cross-surface pass #109: the '重新'
// wording — 22 occurrences in five action groups: regenerate 13,
// re-search 3, re-broadcast 2, re-listen 2, restart 2. Each group
// has exactly one entry function. The one deliberate exception to
// "one place" is the expired-code sentence, written identically in
// 5 places (#80/#101 pinned it as shared wording, so the user
// hears the same sentence wherever expiry shows up). Button labels
// match the button names quoted inside the failure sentences.
// User-tappable retries are buttons; system auto-retry only shows
// up in status lines that name the manual button. v0.6.353 adds
// the two new quotes: the unreachable triage sentence quotes the
// 重新搜索 button, and the dead-listener warning under the host
// code quotes the 重新开启监听 button.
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
  test('total: 22 重新 across the library', () {
    expect(_count(_lib(), '重新'), 22);
  });

  test('regenerate: 13, with the expired sentence shared five times', () {
    final src = _lib();
    expect(_count(src, '重新生成'), 13);
    expect(_count(src, '配对码已失效，请重新生成。'), 5);
    expect(_count(src, '对方配对码已锁定，请对方重新生成。'), 1);
    expect(_count(src, '配对码已过期，请对方重新生成。'), 1);
    expect(_count(src, '这个配对码已经用过了，请对方重新生成。'), 1);
    expect(_count(src, '错误次数太多，这个配对码已锁定，请重新生成。'), 1);
    expect(_count(src, '这个码已用过，请重新生成。'), 1);
    expect(_count(src, "label: const Text('重新生成')"), 2);
    expect(_count(src, 'and the 重新生成'), 1);
  });

  test('re-search and re-broadcast: button plus the quoted name', () {
    final src = _lib();
    // The third 重新搜索 is the v0.6.353 unreachable triage
    // sentence quoting the button.
    expect(_count(src, '重新搜索'), 3);
    expect(_count(src, '重新广播'), 2);
    expect(_count(src, "label: const Text('重新搜索')"), 1);
    expect(_count(src, "label: const Text('重新广播')"), 1);
  });

  test('re-listen twice: button plus the dead-listener warning', () {
    final src = _lib();
    // The second 重新开启监听 is the v0.6.353 warning under the
    // host code, quoting the button exactly.
    expect(_count(src, '重新开启监听'), 2);
    expect(_count(src, '共享已被系统停止，点按钮重新开始。'), 1);
    expect(_count(src, '对方的屏幕共享被系统暂停，等对方重新开始。'), 1);
  });

  test('one entry function per retry group', () {
    final pages = File('lib/session_pages.dart').readAsStringSync();
    final main = File('lib/main.dart').readAsStringSync();
    expect(_count(pages, 'void _regenerate()'), 1);
    expect(_count(pages, '_regenerate();'), 5);
    expect(_count(pages, 'setState(_regenerate)'), 1);
    expect(_count(main, 'void _generate()'), 1);
    expect(_count(pages, 'Future<void> _restartDiscovery() async'), 1);
    expect(_count(pages, 'onPressed: _restartDiscovery'), 1);
    expect(_count(pages, 'Future<void> _rebroadcast() async'), 1);
    expect(_count(pages, 'onPressed: _rebroadcast'), 1);
    expect(_count(pages, 'Future<void> _retryServer() async'), 1);
    expect(_count(pages, 'onPressed: _serverBusy ? null : _retryServer'), 1);
  });
}
