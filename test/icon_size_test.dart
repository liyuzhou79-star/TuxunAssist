// v0.6.184 icon-size set pass: the app has no IconTheme and no
// iconSize override anywhere, so every icon rides the framework
// default of 24 unless it carries an explicit size. The explicit
// set is small and role-bound; this ledger pins it so a one-off
// size on some future surface fails here first. fontSize literals
// are neutralised before counting so type-scale values cannot
// pollute the size census.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

String _lib() => Directory('lib')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .map((f) => f.readAsStringSync())
    .join('\n')
    .replaceAll('fontSize', 'fontSIZE');

int _count(String needle) => needle.allMatches(_lib()).length;

void main() {
  test('no size override exists anywhere', () {
    expect(_count('IconTheme'), 0);
    expect(_count('iconSize'), 0);
  });

  test('the kept explicit sizes are the role-bound set', () {
    // Small inline status family: elapsed timer + accessibility
    // hint at 16, the controller status-row lock at 18.
    // The host banner's compact action row (v0.6.315) adds
    // four at 16: live + paused disconnect, text, file.
    // The two pairing cards (v0.6.317) add ten at 16: five
    // action icons per card.
    expect(_count('size: 16'), 16);
    expect(_count('Icons.lock, size: 18'), 1);
    // Home hero glyph inside its avatar.
    expect(_count('size: 30'), 1);
    // Anti-fraud lead warning glyph.
    expect(_count('size: 36'), 1);
    // Placeholder faces: scanner error + waiting for first frame.
    expect(_count('size: 44'), 2);
    // Adjacent, not icons: the two 180 QR images (pairing
    // card + scan-report card, spec twins since v0.6.204).
    expect(_count('size: 180'), 2);
  });

  test('the private small scales removed in this pass stay gone', () {
    // Received-text card header (was 20) and its two action icons
    // (were comma-form 18, like the two history empty faces).
    expect(_count('size: 20'), 0);
    expect(_count('size: 18,'), 0);
  });

  test('launcher icon graphic sits inside the 66dp safe zone', () async {
    // v0.6.423 new original icon: the old icon turned out to be
    // the Flutter logo itself, so the launcher icon is now a
    // hand-drawn puzzle on a deep navy rounded square (light
    // piece top-left, medium stepped piece middle, blue-gray
    // piece bottom-right). The whole tile is centred inside the
    // 66/108 safe zone (<= 0.611 of the canvas in both
    // directions). assets/app_icon.png carries the same graphic
    // full-bleed (it doubles as the 30px in-app bar logo, where
    // full-bleed is right), so the two agree again — the
    // v0.6.422 mipmap/master split is closed.
    const densities = ['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi'];
    for (final d in densities) {
      final bytes = File(
        'android/app/src/main/res/mipmap-$d/ic_launcher.png',
      ).readAsBytesSync();
      final codec = await ui.instantiateImageCodec(bytes);
      final image = (await codec.getNextFrame()).image;
      final data =
          await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      final pixels = data!.buffer.asUint8List();
      final w = image.width;
      final h = image.height;
      var minX = w, minY = h, maxX = -1, maxY = -1;
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final alpha = pixels[(y * w + x) * 4 + 3];
          if (alpha >= 128) {
            if (x < minX) minX = x;
            if (x > maxX) maxX = x;
            if (y < minY) minY = y;
            if (y > maxY) maxY = y;
          }
        }
      }
      final bw = maxX - minX + 1;
      final bh = maxY - minY + 1;
      expect(bw / w, inInclusiveRange(0.56, 0.61),
          reason: '$d graphic width fraction');
      expect(bh / h, inInclusiveRange(0.56, 0.61),
          reason: '$d graphic height fraction');
      expect(((minX + maxX) / 2 - w / 2).abs() / w, lessThanOrEqualTo(0.02),
          reason: '$d graphic horizontal centre');
      expect(((minY + maxY) / 2 - h / 2).abs() / h, lessThanOrEqualTo(0.02),
          reason: '$d graphic vertical centre');
    }
  });

  test('all three puzzle pieces stay visible against each other', () async {
    // v0.6.423: the 16号改 draft failed exactly here — its
    // bottom-right piece was as dark as the navy tile and
    // vanished on the desktop. Sample 5x5 patches from the
    // xxxhdpi icon (tile spans 40..152 of the 192 canvas):
    // light piece (61, 53), medium bar (93, 90), blue-gray
    // piece (125, 125), navy tile (133, 53). Every pair must
    // be far apart in RGB, and the blue-gray piece must be
    // clearly brighter than the navy tile.
    final bytes = File(
      'android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png',
    ).readAsBytesSync();
    final codec = await ui.instantiateImageCodec(bytes);
    final image = (await codec.getNextFrame()).image;
    final data =
        await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final pixels = data!.buffer.asUint8List();
    final w = image.width;
    List<double> patch(int cx, int cy) {
      var r = 0.0, g = 0.0, b = 0.0;
      for (var y = cy - 2; y <= cy + 2; y++) {
        for (var x = cx - 2; x <= cx + 2; x++) {
          final i = (y * w + x) * 4;
          r += pixels[i];
          g += pixels[i + 1];
          b += pixels[i + 2];
        }
      }
      return [r / 25, g / 25, b / 25];
    }

    double dist(List<double> a, List<double> c) {
      var s = 0.0;
      for (var i = 0; i < 3; i++) {
        s += (a[i] - c[i]) * (a[i] - c[i]);
      }
      return s;
    }

    double luminance(List<double> c) =>
        0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2];

    final light = patch(61, 53);
    final medium = patch(93, 90);
    final gray = patch(125, 125);
    final navy = patch(133, 53);
    // Squared RGB distance > 40^2 for every pair of pieces.
    expect(dist(light, medium), greaterThan(1600.0),
        reason: 'light vs medium pieces');
    expect(dist(medium, gray), greaterThan(1600.0),
        reason: 'medium vs blue-gray pieces');
    expect(dist(light, gray), greaterThan(1600.0),
        reason: 'light vs blue-gray pieces');
    expect(dist(gray, navy), greaterThan(1600.0),
        reason: 'blue-gray piece vs navy tile');
    // The bottom-right piece must read clearly brighter than
    // the tile it sits on.
    expect(luminance(gray) - luminance(navy), greaterThan(40.0),
        reason: 'blue-gray piece brighter than navy tile');
  });
}
