// v0.6.292 third-order cross-surface pass #85: the hidden-apps
// page — four cards (mode segments, auto-home switch, app list
// with three states, footer note). The built-in payment/banking
// protection is pass #18's verdict, not a list entry; the footer
// says so in one sentence and never counts it.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _src() => File('lib/hidden_apps_page.dart').readAsStringSync();

int _count(String needle) => needle.allMatches(_src()).length;

void main() {
  test('four cards, one segmented control with two segments', () {
    expect(_count('Card('), 4);
    expect(_count('SegmentedButton<'), 1);
    expect(_count('ButtonSegment'), 2);
    expect(_count("label: Text('黑名单')"), 1);
    expect(_count("label: Text('白名单')"), 1);
  });

  test('mode sentence: two literals, one ternary', () {
    expect(_count('只有名单里的应用可见。'), 1);
    expect(_count('名单里的应用不可见。'), 1);
  });

  test('auto-home switch: one tile with title and subtitle', () {
    expect(_count('SwitchListTile'), 1);
    expect(_count('名单应用打开时自动回到桌面'), 1);
    expect(_count('打开名单应用时，本机自动按一次主页键。'), 1);
  });

  test('list card: one header, three states, one footer note', () {
    expect(_count('全部应用 · 已选'), 1);
    expect(_count('CircularProgressIndicator'), 1);
    expect(_count('正在读取应用列表…'), 1);
    expect(_count('没读到可启动的应用。'), 1);
    // One SwitchListTile + one row tile: 'ListTile(' matches inside
    // 'SwitchListTile(' (same substring trap as #73's Switch/fadeSwitch).
    expect(_count('ListTile('), 2);
    expect(_count('Icons.visibility_off'), 1);
    expect(_count('支付、银行类应用一直不可见，不用加。'), 1);
  });
}
