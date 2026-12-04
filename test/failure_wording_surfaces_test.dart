// v0.6.321 third-order cross-surface pass #108: the failure
// wording — '失败' ×18 across the library, in four groups:
// 14 user-visible (12 distinct sentences), 2 Rust exception
// sentences, 2 doc-comment mentions. Every failure sentence has
// exactly one exit; no two failure sentences share an exit, and
// no exit emits both a failure and a success sentence. The
// connect-failure sentence is #58's, the NSD five live in the
// three pure text functions (#54/#55), the status-card pair is
// the deliberate #54 second track (raw sub-state readouts), and
// the three one-offs are the failure arms of success/failure
// ternaries. The two Rust sentences are FFI-layer StateErrors
// caught by the fallback logic, never shown in any snackbar.
// v0.6.353 added the 18th: the diagnostics snapshot's
// '上次连接失败' line (a label, not a failure exit).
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
  test('total: 18 失败 across the library', () {
    expect(_count(_lib(), '失败'), 18);
  });

  test('NSD pure functions: five failure sentences, once each', () {
    final lan = File('lib/lan_session.dart').readAsStringSync();
    expect(_count(lan, r"'搜索失败（错误 $error），正在重试…'"), 1);
    expect(_count(lan, r"'搜索失败（错误 $error），已停止重试，点「重新搜索」再试。'"),
        1);
    expect(_count(lan, r"'广播失败（错误 $error），正在重试…'"), 1);
    expect(_count(lan, r"'广播失败（错误 $error），已停止重试，可点「重新广播」再试。'"),
        1);
    expect(_count(lan, "'搜索失败，正在自动重试，也可在下面填地址。'"), 1);
  });

  test('status-card second track: retrying twice, stopped twice + one quote',
      () {
    final pages = File('lib/session_pages.dart').readAsStringSync();
    expect(_count(_lib(), '失败，正在重试'), 2);
    expect(_count(_lib(), '失败，已停止重试'), 3);
    expect(_count(pages, '失败，正在重试'), 2);
    expect(_count(pages, '失败，已停止重试'), 2);
  });

  test('one-off failure sentences, once each', () {
    final src = _lib();
    expect(_count(src, '文件保存失败。'), 1);
    expect(_count(src, '未同意或启动失败。'), 1);
    expect(_count(src, '测试点击发送失败。'), 1);
    expect(_count(src, '连接失败：请确认两台手机在同一个局域网'), 1);
    expect(_count(src, '上次连接失败：'), 1);
  });

  test('Rust exception sentences stay inside the FFI layer', () {
    final core = File('lib/security_core.dart').readAsStringSync();
    expect(_count(core, 'Rust 密钥协商失败'), 1);
    expect(_count(core, 'Rust 加密失败'), 1);
    expect(_count(_lib(), 'Rust 密钥协商失败'), 1);
    expect(_count(_lib(), 'Rust 加密失败'), 1);
  });

  test('doc-comment mentions: one more 已停止重试 quote, one 启动失败', () {
    final main = File('lib/main.dart').readAsStringSync();
    expect(_count(main, "false '启动失败'"), 1);
  });
}
