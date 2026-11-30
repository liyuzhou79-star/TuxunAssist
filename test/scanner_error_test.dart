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
}
