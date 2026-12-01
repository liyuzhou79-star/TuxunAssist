import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:tuxunassist/session_pages.dart';

void main() {
  test('scannerErrorText separates permission denial from other failures',
      () {
    expect(scannerErrorText(MobileScannerErrorCode.permissionDenied),
        '相机权限没开，去「权限检查」里开启后回来扫。');
    expect(scannerErrorText(MobileScannerErrorCode.genericError),
        '相机打不开，可以先返回手动输入。');
    expect(scannerErrorText(MobileScannerErrorCode.unsupported),
        '相机打不开，可以先返回手动输入。');
  });

  test('scanFrameRect is a centred square at 72% of the short side', () {
    // Portrait preview: width is the short side.
    final portrait = scanFrameRect(const Size(400, 800));
    expect(portrait.width, closeTo(288, 0.001));
    expect(portrait.height, portrait.width);
    expect(portrait.left, closeTo(56, 0.001));
    expect(portrait.top, closeTo(256, 0.001));
    // Landscape preview: height is the short side.
    final landscape = scanFrameRect(const Size(800, 400));
    expect(landscape.width, closeTo(288, 0.001));
    expect(landscape.left, closeTo(256, 0.001));
    expect(landscape.top, closeTo(56, 0.001));
    // Square preview: margins are 14% on every side.
    final square = scanFrameRect(const Size(300, 300));
    expect(square.left, closeTo(42, 0.001));
    expect(square.top, closeTo(42, 0.001));
  });

  test('scannerActionsLive only when initialized and error-free', () {
    // Start-up window: the camera has not settled yet, the
    // controller would throw if called.
    expect(scannerActionsLive(isInitialized: false, hasError: false),
        isFalse);
    expect(scannerActionsLive(isInitialized: false, hasError: true),
        isFalse);
    // Error state: recovery is leave-and-re-enter, actions rest.
    expect(scannerActionsLive(isInitialized: true, hasError: true),
        isFalse);
    // Live camera: actions work exactly as before.
    expect(scannerActionsLive(isInitialized: true, hasError: false),
        isTrue);
  });

  test('truncateTextMessage enforces the 500-char receive cap', () {
    final under = 'a' * 499;
    final exact = 'a' * 500;
    final over = 'a' * 501;
    expect(truncateTextMessage(under), under);
    expect(truncateTextMessage(exact), exact);
    expect(truncateTextMessage(over), exact);
    expect(truncateTextMessage(over).length, kTextMessageMax);
    expect(truncateTextMessage(''), '');
  });

  test('truncateTextMessage counts grapheme clusters, not code units',
      () {
    // '👍🏽' is one user-perceived character (what the sender
    // field's maxLength counts) but four UTF-16 code units.
    // A conforming 500-cluster message is 2000 code units
    // long and must pass the receiver unchanged (v0.6.146).
    const emoji = '👍🏽';
    final exactEmoji = emoji * 500;
    expect(exactEmoji.length, 2000);
    expect(truncateTextMessage(exactEmoji), exactEmoji);
    // 501 clusters truncate to exactly the first 500, the
    // last cluster whole — equality proves no surrogate pair
    // was split (a split would leave a lone surrogate and
    // fail this comparison).
    expect(truncateTextMessage(emoji * 501), exactEmoji);
    // A cluster straddling the old code-unit boundary
    // survives whole instead of being cut in half.
    final head = 'a' * 499;
    expect(truncateTextMessage('$head${emoji}b'), '$head$emoji');
  });
}
