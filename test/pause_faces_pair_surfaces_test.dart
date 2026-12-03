// v0.6.295 third-order cross-surface pass #88: the pause faces
// pair — three pause reasons, one face per side each, in the same
// order. The host names the mechanism; the controller only states
// what it sees. The list-hidden line is the deliberate asymmetry:
// the host says '名单应用', the controller never says '名单'.
// The reason set itself is owner_pause's pin, not this file's.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _hostBuild() {
  final src = File('lib/session_pages.dart').readAsStringSync();
  final state = src.indexOf('class _HostSessionPageState');
  final build =
      src.indexOf('Widget build(BuildContext context) {', state);
  final end = src.indexOf('class ControllerSessionPage', state);
  return src.substring(build, end);
}

String _controllerPreBuild() {
  final src = File('lib/session_pages.dart').readAsStringSync();
  final state = src.indexOf('class _ControllerSessionPageState');
  final build =
      src.indexOf('Widget build(BuildContext context) {', state);
  return src.substring(state, build);
}

int _count(String region, String needle) =>
    needle.allMatches(region).length;

void main() {
  test('host chips: three pause faces, one each, in order', () {
    final reg = _hostBuild();
    const faces = ['已暂停协助', '名单应用已暂停共享', '敏感应用已暂停共享'];
    for (final face in faces) {
      expect(_count(reg, face), 1);
    }
    expect(reg.indexOf(faces[0]) < reg.indexOf(faces[1]), isTrue);
    expect(reg.indexOf(faces[1]) < reg.indexOf(faces[2]), isTrue);
  });

  test('controller lines: three pause lines, one each, in order', () {
    final reg = _controllerPreBuild();
    const lines = [
      '对方已暂停协助',
      '当前应用已被对方设为不可见',
      '敏感应用已暂停共享',
    ];
    for (final line in lines) {
      expect(_count(reg, line), 1);
    }
    expect(reg.indexOf(lines[0]) < reg.indexOf(lines[1]), isTrue);
    expect(reg.indexOf(lines[1]) < reg.indexOf(lines[2]), isTrue);
  });

  test('reason keys: ownerPaused, appHidden, sensitive, one each', () {
    final reg = _controllerPreBuild();
    expect(_count(reg, "case 'ownerPaused'"), 1);
    expect(_count(reg, "case 'appHidden'"), 1);
    expect(_count(reg, "case 'sensitive'"), 1);
  });

  test('list-hidden asymmetry: controller never says 名单', () {
    expect(_count(_controllerPreBuild(), '名单'), 0);
    expect(_count(_hostBuild(), '名单应用已暂停共享'), 1);
  });
}
