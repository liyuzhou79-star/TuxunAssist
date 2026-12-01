// v0.6.195 button-variant set pass: a button's variant IS
// its weight in this app — filled is the primary commit,
// outlined is the secondary action, plain text is the light
// action, and no surface may give the same weight two faces.
// Filled carries the dialog confirms (including the
// v0.6.179 destructive error-filled helper) and the page
// primaries; its .tonal pair is the permissions page's
// in-row grant actions, the one place a full fill does not
// fit. Outlined carries the card and quick actions, mostly
// in .icon form. TextButton carries the dialog cancel side
// (v0.6.179) and inline text actions. ElevatedButton is
// zero app-wide: shadow belongs to dialogs only (v0.6.186),
// button weight is expressed by fill and outline alone.
// This ledger pins the constructor census so a new button
// in the wrong variant fails here first.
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
  test('filled is the primary family', () {
    // The app lock (v0.6.207) added three plain filled:
    // the lock face's 解锁 and the two PIN dialogs'
    // confirms （保存 / 确认）.
    expect(_count('FilledButton('), 26);
    // The host banner's 恢复协助 joined the .icon ranks in
    // v0.6.205 (the paused face's lead action); the lock
    // face's 用指纹解锁 joined in v0.6.207.
    expect(_count('FilledButton.icon('), 4);
    expect(_count('FilledButton.tonal('), 2);
  });

  test('outlined is the secondary family', () {
    expect(_count('OutlinedButton('), 8);
    // The scanner's bottom-bar camera pair joined the
    // .icon ranks in v0.6.203 (labelled utility toggles);
    // the host banner's paused-face 断开连接 joined in
    // v0.6.205 (the filled slot is resume's while paused).
    expect(_count('OutlinedButton.icon('), 23);
  });

  test('text is the light family', () {
    // The scan-report card's 带入 action joined in v0.6.204;
    // the stop menu's four actions joined in v0.6.205
    // （暂停/恢复 two branch sites, 结束， 继续/关闭）; the
    // owner alert's 知道了 joined in v0.6.206; the two PIN
    // dialogs' cancels joined in v0.6.207.
    expect(_count('TextButton('), 24);
    expect(_count('TextButton.icon('), 2);
  });

  test('no elevated button exists', () {
    expect(_count('ElevatedButton'), 0);
  });
}
