// v0.6.282 third-order cross-surface pass #75: the
// settings page is one page with four cards. Switches
// exist only for the app's own settings; rows only
// navigate or copy; the stream quality is one
// three-tier segmented control.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _file() => File('lib/settings_page.dart').readAsStringSync();

int _count(String needle) => needle.allMatches(_file()).length;

void main() {
  test('four cards, one page', () {
    expect(_count('Card('), 4);
    expect(_count("Text('设置')"), 1);
    expect(_count("Text('本机名称'"), 1);
    expect(_count("Text('画面清晰度'"), 1);
  });

  test('three switches, all app-owned settings', () {
    expect(_count('SwitchListTile('), 3);
    expect(_count("title: const Text('会话时保持屏幕常亮')"), 1);
    expect(_count("title: const Text('应用锁')"), 1);
    expect(_count("title: const Text('启动时提醒连接 Shizuku')"), 1);
  });

  test('three plain rows, none of them a switch', () {
    // ListTile( also matches the three SwitchListTile( hits.
    expect(_count('ListTile(') - _count('SwitchListTile('), 3);
    expect(_count("title: const Text('注入方式')"), 1);
    expect(_count("title: const Text('协助时不可见的应用')"), 1);
    expect(_count("title: const Text('复制诊断信息')"), 1);
  });

  test('one segmented control, three quality tiers', () {
    expect(_count('SegmentedButton<int>('), 1);
    expect(_count('ButtonSegment<int>(value: 480'), 1);
    expect(_count('ButtonSegment<int>(value: 540'), 1);
    expect(_count('ButtonSegment<int>(value: 720'), 1);
    expect(_count("label: Text('流畅')"), 1);
    expect(_count("label: Text('标准')"), 1);
    expect(_count("label: Text('清晰')"), 1);
  });

  test('diagnostics snapshot restates four of the settings', () {
    // Card titles above (1 each) plus one snapshot line each.
    expect(_count('本机名称'), 2);
    expect(_count('画面清晰度'), 2);
    expect(_count('会话时保持屏幕常亮'), 2);
    expect(_count('启动时提醒连接 Shizuku'), 2);
    // The app-lock state is not in the snapshot: the snapshot
    // is for connection debugging, the lock is unrelated.
    expect(_count('应用锁'), 1);
  });
}
