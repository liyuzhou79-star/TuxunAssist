// v0.6.199 app-bar set pass: every page carries
// exactly one app bar, and the bar's form is the
// page's role. TITLES come in three forms: constant
// page names (9 — eight written as one-liners, plus
// the one action bar below), one dynamic title (the
// controller's "assisting: <name>", ellipsised so a
// long name never squeezes the actions), and one
// brand title (home's icon + wordmark row — home is
// the root, its title is the app's identity). ACTIONS
// come in three tiers: none (9 — the page's actions
// live in its content; the host session bar is bare
// BY ROLE, because the assisted side's stop lives on
// the big in-page banner, the notification and the
// overlay bar, never on a small bar icon; the scanner
// joined this tier in v0.6.203 when its camera buttons
// moved to a labelled bottom control bar), one (the
// permissions refresh — the page is all system state
// and must re-read on demand), and session actions
// (the controller's three session buttons; send
// actions disable while the picture is not live,
// disconnect never disables — leaving must always
// work). Every bar action is an IconButton with a
// tooltip. The chassis is theme + framework only:
// no SliverAppBar, no centerTitle, no
// automaticallyImplyLeading, no titleTextStyle
// anywhere. Counts run on whitespace-normalised
// source. This ledger pins the census so a new page
// with the wrong bar form fails here first.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() {
  final raw = Directory('lib')
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .map((f) => f.readAsStringSync())
      .join('\n');
  return raw.replaceAll(RegExp(r'\s+'), ' ');
}

int _count(String needle) => needle.allMatches(_lib()).length;

void main() {
  test('every scaffold but the lock face carries one app bar', () {
    // The app-lock face (v0.6.207) is the tabled exception:
    // a full-screen lock has no bar by design — nothing to
    // navigate to, nothing to title.
    expect(_count('Scaffold('), 13);
    expect(_count('AppBar('), 12);
  });

  test('title forms: constant 10, dynamic 1, brand 1', () {
    // One-liner constant titles (the scanner's bar became
    // a one-liner in v0.6.203 when its actions moved out;
    // the hidden-apps page joined in v0.6.206).
    expect(_count('AppBar(title: const Text('), 9);
    // Constant title on the one multi-line action bar.
    expect(_count('AppBar( title: const Text('), 1);
    // The controller's live session title.
    expect(_count('AppBar( title: Text('), 1);
    // Home's brand row.
    expect(_count('AppBar( title: Row('), 1);
  });

  test('no bar overrides the theme or the back behaviour', () {
    expect(_count('SliverAppBar'), 0);
    expect(_count('centerTitle'), 0);
    expect(_count('automaticallyImplyLeading'), 0);
    expect(_count('titleTextStyle'), 0);
  });

  test('the four bar actions all carry their tooltips', () {
    expect(_count("tooltip: '刷新状态'"), 1);
    expect(_count("tooltip: '发文件'"), 1);
    expect(_count("tooltip: '发文字'"), 1);
    expect(_count("tooltip: '断开'"), 1);
  });
}
