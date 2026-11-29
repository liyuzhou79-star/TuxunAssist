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
}
