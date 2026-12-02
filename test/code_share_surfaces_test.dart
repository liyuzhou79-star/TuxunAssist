// v0.6.253 third-order cross-surface pass #46: the
// pairing code's SHARE surfaces. Two _shareCode
// entrances (demo page, host page) build their
// text at tap time from the live code (#45) in one
// sentence shape whose '5 分钟内有效' matches the
// protocol's actual code lifetime (#24). The
// address suffix is a deliberate variant: the demo
// page never carries one (it has no address), the
// host appends it only when its _ip is known (#7).
// Expired or absent codes cannot be shared: the
// buttons disable and the bodies re-guard null.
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
  test('two code-share entrances among five text shares', () {
    // Code shares x2 + history exports x2 + received
    // text x1.
    expect(_count('NativeBridge.shareText('), 5);
    expect(_count('void _shareCode()'), 2);
  });

  test('the validity wording matches the protocol lifetime', () {
    // Demo text + both host variants.
    expect(_count('5 分钟内有效'), 3);
  });

  test('the address suffix exists in exactly one variant', () {
    expect(_count('，地址 \$ip'), 1);
  });

  test('both share buttons disable when expired or codeless', () {
    expect(_count('expired || pairing == null ? null : _shareCode'), 1);
    expect(_count('expired || _pairing == null ? null : _shareCode'), 1);
  });
}
