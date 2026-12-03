// v0.6.288 third-order cross-surface pass #81: the about page
// is a static three-card page — identity card, anti-abuse card
// (five bullets), license card. The version line is pass #13;
// this pass pins only the structure: card count, bullet count,
// license literal. No buttons, no state on the page.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _about() {
  final src = File('lib/main.dart').readAsStringSync();
  return src.substring(src.indexOf('class AboutPage'));
}

int _count(String needle) => needle.allMatches(_about()).length;

void main() {
  test('three cards, one title, one version line', () {
    expect(_count('Card('), 3);
    expect(_count("Text('TuxunAssist'"), 1);
    expect(_count('版本 \$kAppVersion'), 1);
    expect(_count("AppBar(title: const Text('关于'))"), 1);
  });

  test('anti-abuse card: five bullets, each once', () {
    expect(_count('防滥用设计'), 1);
    expect(_count('• '), 5);
    expect(_count('配对码 5 分钟过期、只能用一次、输错 5 次锁定。'), 1);
    expect(_count('每次共享都要系统弹窗同意，不能后台偷开。'), 1);
    expect(_count('共享时有常驻通知，被协助的一方随时可以断开。'), 1);
    expect(_count('输密码、支付等敏感画面会自动变黑。'), 1);
    expect(_count('无账号、不录制、画面不经过任何服务器。'), 1);
  });

  test('license card: one line, GPLv3 once', () {
    expect(_count('开源许可'), 1);
    expect(_count('GPLv3'), 1);
    expect(_count('Icons.code'), 1);
  });

  test('spacing: 12 gaps between cards, 16 padding in three places', () {
    expect(_count('const SizedBox(height: 12)'), 2);
    expect(_count('EdgeInsets.all(16)'), 3);
  });
}
