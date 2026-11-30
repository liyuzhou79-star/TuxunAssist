import 'package:flutter_test/flutter_test.dart';
import 'package:tuxunassist/root_status.dart';

void main() {
  group('rootStatusLabel', () {
    test('maps the three status codes, unknown codes fall back honestly',
        () {
      expect(rootStatusLabel('notRooted'), '未检测到 Root');
      expect(rootStatusLabel('notAuthorized'), '已 Root 未授权');
      expect(rootStatusLabel('authorized'), '已授权');
      // An unknown or future code must not dress up as a known
      // state (same posture as the Shizuku label's fallback).
      expect(rootStatusLabel('unavailable'), '不可用');
      expect(rootStatusLabel(''), '不可用');
    });
  });

  group('effectiveTierLabel', () {
    test('root wins, then shizuku, then accessibility', () {
      expect(effectiveTierLabel('authorized', 'authorized'), 'Root 注入');
      expect(effectiveTierLabel('authorized', 'notAuthorized'), 'Root 注入');
      expect(
          effectiveTierLabel('notAuthorized', 'authorized'), 'Shizuku 注入');
      expect(effectiveTierLabel('notRooted', 'authorized'), 'Shizuku 注入');
    });

    test('unauthorized tiers never claim an injection path', () {
      expect(effectiveTierLabel('notRooted', 'notRunning'), '无障碍');
      expect(effectiveTierLabel('notAuthorized', 'notAuthorized'), '无障碍');
      expect(effectiveTierLabel('', ''), '无障碍');
    });
  });
}
