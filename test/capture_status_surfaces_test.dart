// v0.6.275 third-order cross-surface pass #68: the
// capture state is presented in three places that
// agree on one cause. The stop reason has one label
// function (captureStopReasonLabel) called once in
// settings diagnostics; the host's stopped face is
// one line with a restart button; the controller
// only ever reads the 'capturePaused' wire message
// and renders one line for it.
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
  test('stop reason label, one definition one call', () {
    expect(_count('captureStopReasonLabel('), 2);
    expect(_count('String captureStopReasonLabel('), 1);
    expect(_count("'抓屏服务："), 1);
    expect(_count("'抓屏帧数："), 1);
    expect(_count("'上次停止原因："), 1);
  });

  test('host stopped face, one line, one restart button twice', () {
    expect(_count("'共享已被系统停止，点按钮重新开始。'"), 1);
    expect(_count("'开始共享屏幕'"), 2);
  });

  test('controller reads only the capturePaused wire message', () {
    expect(_count("'capturePaused'"), 5);
    expect(
        _count("'对方的屏幕共享被系统暂停，等对方重新开始。'"), 1);
  });

  test('revoked flag, one setter guarded by one reason check', () {
    expect(_count('_captureRevoked'), 6);
    expect(_count("status['stopReason'] == 'revoked'"), 1);
  });
}
