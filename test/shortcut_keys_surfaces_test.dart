// v0.6.284 third-order cross-surface pass #77: the
// controller shortcut-key bar is three buttons, three
// keys, one gate, one sender. The host dispatches
// each received key through one bridge call; the
// only other dispatchKey call is the automatic Home
// press on a list-hidden app (auto-home on).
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
  test('three buttons, three keys, one sender', () {
    expect(_count('_sendKey('), 4);
    expect(_count("_sendKey('back')"), 1);
    expect(_count("_sendKey('home')"), 1);
    expect(_count("_sendKey('recents')"), 1);
    expect(_count("label: const Text('返回')"), 1);
    expect(_count("label: const Text('桌面')"), 1);
    expect(_count("label: const Text('最近')"), 1);
  });

  test('each button carries its own icon, once', () {
    expect(_count('icon: const Icon(Icons.arrow_back)'), 1);
    expect(_count('icon: const Icon(Icons.home_outlined)'), 1);
    expect(_count('icon: const Icon(Icons.layers_outlined)'), 1);
  });

  test('one bridge call, two call sites', () {
    expect(_count('dispatchKey('), 3);
    expect(_count("dispatchKey(msgString(msg, 'key') ?? '')"), 1);
    expect(_count("dispatchKey('home')"), 1);
  });
}
