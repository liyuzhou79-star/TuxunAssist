// v0.6.304 third-order cross-surface pass #97: home page structure
// as a set — two hero cards (one definition, two calls), the
// conditional latest-session card (one call), and the secondary-entry
// card (four rows, four chevrons, three dividers, four guarded taps).
// Each row title appears once on the home page and once as the
// destination page's AppBar title.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _homeRegion() {
  final src = File('lib/main.dart').readAsStringSync();
  final start = src.indexOf('class HomePage extends StatefulWidget {');
  final end = src.indexOf('class _LatestSessionCard');
  return src.substring(start, end);
}

int _count(String region, String needle) =>
    needle.allMatches(region).length;

void main() {
  test('hero cards: one definition, two calls, titles once each', () {
    final src = File('lib/main.dart').readAsStringSync();
    expect(_count(src, 'class _HeroCard extends'), 1);
    expect(_count(src, 'const _HeroCard({'), 1);
    final reg = _homeRegion();
    expect(_count(reg, '_HeroCard('), 2);
    expect(_count(reg, "'协助别人'"), 1);
    expect(_count(reg, "'请求协助'"), 1);
    expect(_count(reg, "'看对方屏幕，帮对方操作。'"), 1);
    expect(_count(reg, "'让对方看你的屏幕，帮你操作。'"), 1);
    expect(_count(reg, 'Icons.support_agent'), 1);
    expect(_count(reg, 'Icons.help_outline'), 1);
    expect(_count(reg, 'scheme.primaryContainer'), 1);
    expect(_count(reg, 'scheme.secondaryContainer'), 1);
    expect(_count(reg, 'onTap: _openJoin,'), 1);
    expect(_count(reg, 'onTap: _openHost,'), 1);
  });

  test('latest card: one conditional call, one entrance key', () {
    final reg = _homeRegion();
    expect(_count(reg, 'if (_latest != null) ...['), 1);
    expect(_count(reg, '_LatestSessionCard('), 1);
    expect(_count(reg, "ValueKey('homeLatest')"), 1);
  });

  test('entry card: four rows, four chevrons, three dividers', () {
    final reg = _homeRegion();
    expect(_count(reg, 'ListTile('), 4);
    expect(_count(reg, 'Icons.chevron_right'), 4);
    expect(
        _count(reg, 'const Divider(height: 1, indent: 16, endIndent: 16)'),
        3);
    expect(_count(reg, 'onTap: () => _guardedNav('), 4);
    expect(_count(reg, 'Entrance('), 4);
    expect(_count(reg, "ValueKey('homeJoin')"), 1);
    expect(_count(reg, "ValueKey('homeHost')"), 1);
    expect(_count(reg, "ValueKey('homeGroup')"), 1);
    expect(_count(reg, "const Text('TuxunAssist')"), 1);
  });

  test('row titles pair with destination AppBar titles', () {
    final main = File('lib/main.dart').readAsStringSync();
    expect(_count(main, "'权限检查'"), 2);
    expect(_count(main, "'本机配对演示'"), 2);
    expect(_count(main, "'关于'"), 2);
    expect(_count(main, "'设置'"), 1);
    final settings = File('lib/settings_page.dart').readAsStringSync();
    expect(_count(settings, "Text('设置')"), 1);
  });
}
