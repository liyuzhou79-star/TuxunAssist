// v0.6.201 image set pass: the app has exactly four
// raster-image surfaces and every one of them IS
// content, never decoration. The two pairing QRs
// (QrVersions.auto both): the card's small code is a
// fixed 180 inside its card and dims through
// AnimatedOpacity, the big dialog code is sized to
// the viewport height (bigQrSize — the whole code
// must fit one screen to be scanned) and dims
// through the face swap; the mechanisms differ by
// surface structure under one spec (v0.6.187).
// v0.6.204 adds a fifth surface, a third QR: the
// scan-report card's web QR — same auto version rule,
// same fixed 180, same AnimatedOpacity dim (its token
// dies with the pairing, so it shares the pairing
// card's expired face exactly). v0.6.313 adds a sixth
// surface, the hidden-apps icons: one Image.memory
// site rendering system icons at 40dp with
// BoxFit.cover; the bytes come from PackageManager,
// never the network. The
// one session frame (Image.memory): BoxFit.fill is
// NOT a stretch — the surrounding Stack is sized to
// the frame's true displayed rect (computed with
// contain math, and the gesture mapping is built on
// that rect), so the picture fills a same-aspect box;
// gaplessPlayback keeps frame swaps from flashing
// empty. The one asset image is the home brand bar's
// 30dp app icon. The zeros are by design and
// privacy-shaped: no Image.network, no AssetImage /
// MemoryImage providers — this app has no server and
// loads no remote picture; every frame byte arrives
// over the encrypted LAN channel. There are also no
// background or decorative images anywhere: pages
// get their texture from cards and tonal colour.
// Counts run on whitespace-normalised source. This
// ledger pins the census so a remote image (or a
// fifth surface) fails here first.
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
  test('six image surfaces: QR 3, frame 1, brand icon 1, app icons 1', () {
    expect(_count('QrImageView('), 3);
    // The session frame (1) plus the hidden-apps icons (v0.6.313):
    // one Image.memory call site, 40dp, BoxFit.cover — the bytes
    // come from the system package manager, never the network.
    expect(_count('Image.memory('), 2);
    expect(_count('Image.asset('), 1);
  });

  test('no network or provider images exist by design', () {
    expect(_count('Image.network('), 0);
    expect(_count('AssetImage('), 0);
    expect(_count('MemoryImage('), 0);
  });

  test('both QRs ride the auto version rule', () {
    expect(_count('QrVersions.auto'), 3);
    expect(_count('size: 180'), 2);
    expect(_count('bigQrSize('), 2);
  });

  test('the frame fills its exact-aspect box without flashing', () {
    expect(_count('fit: BoxFit.fill'), 1);
    expect(_count('gaplessPlayback: true'), 1);
    expect(_count("semanticLabel: '对方的屏幕画面'"), 1);
  });
}
