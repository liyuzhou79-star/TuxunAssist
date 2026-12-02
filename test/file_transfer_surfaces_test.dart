// v0.6.272 third-order cross-surface pass #65: the file-transfer
// mixin — one mixin (_FileTransfer, one definition, mixed into
// both session pages), eight snackbar lines each once, all via
// the mixin's own _snack, one offer dialog, and one leg-reset
// call (controller only). The wire fileAnswer is pass #36 and
// the landing order is pass #29, neither re-pinned here.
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
  test('one mixin, two hosts', () {
    expect(_count('mixin _FileTransfer'), 1);
    expect(_count('with _FileTransfer'), 2);
    expect(_count('Future<void> sendFile() async'), 1);
    expect(_count('handleFileMessage('), 3);
  });

  test('eight transfer lines appear once each', () {
    expect(_count('读不到这个文件。'), 1);
    expect(_count('文件超过 4 MB，发不了。'), 1);
    expect(_count('文件已发送。'), 1);
    expect(_count('文件没发出去：对方没确认或拒绝了。'), 1);
    expect(_count('文件没发出去：连接有问题。'), 1);
    expect(_count('对方的文件没发过来，这次接收已取消。'), 1);
    expect(_count('收到的文件和对方确认的不一致，已拒绝。'), 1);
    expect(_count('文件保存失败。'), 1);
    expect(_count('void _snack('), 1);
  });

  test('one offer dialog; leg reset controller-only; gates differ', () {
    expect(_count('对方想发来文件'), 1);
    expect(_count('resetTransferForNewLeg('), 2);
    expect(_count('onPressed: fileBusy ? null : sendFile,'), 1);
    expect(
        _count('onPressed: (fileBusy || !_controlsLive) ? null : sendFile,'),
        1);
  });
}
