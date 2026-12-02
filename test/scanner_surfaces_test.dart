// v0.6.266 third-order cross-surface pass #59: the scanner page's
// every line has exactly one home — the error wording is picked by
// one pure function from the error code (never from platform text),
// the frame rect and the button gate are each one function with
// one call, and the join entry + permissions camera row point at
// the same page with the same words.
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
  test('one error-wording function, one call', () {
    expect(_count('scannerErrorText('), 2);
    expect(_count('String scannerErrorText('), 1);
    expect(_count('相机权限没开，去「权限检查」里开启后回来扫。'), 1);
    expect(_count('相机打不开，可以先返回手动输入。'), 1);
  });

  test('one frame function, one call; one gate function, one call', () {
    expect(_count('scanFrameRect('), 2);
    expect(_count('Rect scanFrameRect('), 1);
    expect(_count('scannerActionsLive('), 2);
    expect(_count('bool scannerActionsLive('), 1);
  });

  test('each scanner line appears once', () {
    expect(_count('扫描配对二维码'), 1);
    expect(_count('正在打开相机…'), 1);
    expect(_count('将对方屏幕上的配对二维码放入框内'), 1);
    expect(_count('手电筒'), 1);
    expect(_count('切换摄像头'), 1);
    expect(_count("const Text('返回手动输入')"), 1);
    expect(_count("label: const Text('扫码')"), 1);
    expect(_count('扫码连接时用。'), 1);
    expect(_count('torch == TorchState.on'), 1);
  });
}
