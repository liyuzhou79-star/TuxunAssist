// v0.6.289 third-order cross-surface pass #82: the received
// text card's share/copy pair — one share call (system share
// sheet) and one copy call (clipboard + plain '已复制。'
// snackbar), one label and one icon each. The snackbar's full
// form is pass #66; this pass pins the pair itself. The file
// card's '分享文件' pair is pass #66 and stays separate.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _textCard() {
  final src = File('lib/session_pages.dart').readAsStringSync();
  final start = src.indexOf('class _ReceivedTextCard');
  final end = src.indexOf('class _ReceivedFileCard');
  return src.substring(start, end);
}

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n');

int _count(String needle) => needle.allMatches(_textCard()).length;
int _countLib(String needle) => needle.allMatches(_lib()).length;

void main() {
  test('share: one call, one label, one icon', () {
    expect(_countLib('NativeBridge.shareText(text)'), 1);
    expect(_count("label: const Text('分享')"), 1);
    expect(_count('Icons.share'), 1);
  });

  test('copy: one call, one label, one icon', () {
    expect(_countLib('Clipboard.setData(ClipboardData(text: text))'), 1);
    expect(_count("label: const Text('复制')"), 1);
    expect(_count('Icons.content_copy'), 1);
  });

  test('copy feedback is the plain form, title is the card title', () {
    expect(_count("const SnackBar(content: Text('已复制。'))"), 1);
    expect(_count('对方发来文字'), 1);
  });

  test('body is selectable text, never auto-copied or auto-opened', () {
    expect(_count('SelectableText(text)'), 1);
    expect(_count('shareText(text)'), 1);
  });
}
