import 'package:flutter_test/flutter_test.dart';
import 'package:tuxunassist/native_bridge.dart';

void main() {
  group('captureStopReasonLabel', () {
    test('the two real stop paths get their own labels', () {
      expect(captureStopReasonLabel('user'), '用户停止');
      expect(captureStopReasonLabel('revoked'), '系统停止');
    });

    test('missing or unknown values read as none', () {
      expect(captureStopReasonLabel(null), '无');
      expect(captureStopReasonLabel(''), '无');
      expect(captureStopReasonLabel('anything-else'), '无');
    });

    test('non-string values read as none instead of throwing', () {
      expect(captureStopReasonLabel(42), '无');
      expect(captureStopReasonLabel(true), '无');
    });
  });
}
