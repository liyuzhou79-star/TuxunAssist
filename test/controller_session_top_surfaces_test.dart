// v0.6.294 third-order cross-surface pass #87: the controller
// session page top area — title bar with three icon buttons, the
// single _statusText line, the shared formatFps readout, the
// no-accessibility hint. The three pause lines inside _statusText
// are pass #88's pairing pin, not this file's.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _buildRegion() {
  final src = File('lib/session_pages.dart').readAsStringSync();
  final state = src.indexOf('class _ControllerSessionPageState');
  final build =
      src.indexOf('Widget build(BuildContext context) {', state);
  return src.substring(build);
}

String _stateRegion() {
  final src = File('lib/session_pages.dart').readAsStringSync();
  final state = src.indexOf('class _ControllerSessionPageState');
  final build =
      src.indexOf('Widget build(BuildContext context) {', state);
  return src.substring(state, build);
}

int _count(String region, String needle) =>
    needle.allMatches(region).length;

void main() {
  test('title bar with three icon buttons, one tooltip each', () {
    final reg = _buildRegion();
    expect(_count(reg, '正在协助：'), 1);
    expect(_count(reg, 'IconButton('), 3);
    expect(_count(reg, "tooltip: '发文件'"), 1);
    expect(_count(reg, "tooltip: '发文字'"), 1);
    expect(_count(reg, "tooltip: '断开'"), 1);
  });

  test('status line comes from one _statusText getter', () {
    expect(_count(_buildRegion(), 'Text(_statusText)'), 1);
    expect(_count(_stateRegion(), 'String get _statusText {'), 1);
  });

  test('fps readout uses the shared formatFps call', () {
    // One call; the other 'formatFps' in the region is a comment.
    expect(_count(_buildRegion(), 'formatFps(value)'), 1);
  });

  test('no-accessibility hint and disconnected-face button', () {
    final reg = _buildRegion();
    expect(
        _count(reg, '对方还没开无障碍：能看画面，点按和按键不会生效。'), 1);
    expect(_count(reg, "label: const Text('断开连接')"), 1);
  });
}
