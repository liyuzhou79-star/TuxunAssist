// v0.6.313 hidden-apps icons + dividers (user-directed, from his
// screenshot): every row shows the app's system icon (40x40,
// rounded 12dp) with a faint divider between rows. Icons come
// from one batch bridge call per page open, cached in state; a
// neutral placeholder stands in for any icon the system will
// not hand over. The list stays owner-only and still rides the
// MAIN/LAUNCHER <queries> route — no QUERY_ALL_PACKAGES.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n');

int _count(String region, String needle) =>
    needle.allMatches(region).length;

void main() {
  test('one batch icon call: one definition, one caller', () {
    final src = _lib();
    expect(_count(src, 'appIcons('), 2);
    expect(
        _count(File('lib/native_bridge.dart').readAsStringSync(),
            'appIcons('),
        1);
    expect(
        _count(File('lib/hidden_apps_page.dart').readAsStringSync(),
            'NativeBridge.appIcons('),
        1);
    // The batch is loaded once per page open, in _loadIcons only.
    final page = File('lib/hidden_apps_page.dart').readAsStringSync();
    expect(_count(page, '_loadIcons('), 2);
    // Cached in state, read back in the icon slot only.
    expect(_count(page, '_icons[package]'), 1);
  });

  test('icon slot: 40x40, rounded 12, placeholder when missing', () {
    final page = File('lib/hidden_apps_page.dart').readAsStringSync();
    expect(_count(page, 'width: 40'), 2);
    expect(_count(page, 'height: 40'), 2);
    expect(_count(page, 'BorderRadius.circular(12)'), 2);
    expect(_count(page, 'Image.memory('), 1);
    expect(_count(page, 'Icons.apps'), 1);
    expect(_count(page, 'ClipRRect('), 1);
    // Icon arrival and the listed-state toggle both fade.
    expect(_count(page, 'fadeSwitch('), 2);
  });

  test('one faint divider between rows, after the icon', () {
    final page = File('lib/hidden_apps_page.dart').readAsStringSync();
    expect(_count(page, 'Divider('), 1);
    expect(_count(page, 'indent: 72'), 1);
    expect(_count(page, 'endIndent: 16'), 1);
    // Four cards enter staggered; rows do not stagger (a list
    // this long would waste a timer per row) — icons fade instead.
    expect(_count(page, 'Entrance('), 4);
  });
}
