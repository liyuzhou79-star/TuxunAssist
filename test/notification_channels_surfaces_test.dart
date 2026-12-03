// v0.6.298 third-order cross-surface pass #91: the two notification
// channels — the ongoing sharing notification (foreground service,
// always stoppable) and the owner-only alert when a listed app is
// opened. Exactly two NotificationCompat builders in the whole tree;
// the host page names the notification's stop action by its own words.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _captureService() => File(
        'android/app/src/main/kotlin/com/tuxunassist/android/CaptureService.kt')
    .readAsStringSync();

String _mainActivity() => File(
        'android/app/src/main/kotlin/com/tuxunassist/android/MainActivity.kt')
    .readAsStringSync();

int _count(String region, String needle) =>
    needle.allMatches(region).length;

void main() {
  test('exactly two notification builders, two channels', () {
    final kt = _captureService() + _mainActivity();
    expect(_count(kt, 'NotificationCompat.Builder('), 2);
    expect(_count(kt, 'val channelId = "capture"'), 1);
    expect(_count(kt, 'val channelId = "owner_alerts"'), 1);
    expect(_count(kt, 'NotificationChannel(channelId, "屏幕共享"'), 1);
    expect(_count(kt, 'NotificationChannel(\n                        channelId, "名单提醒"'), 1);
  });

  test('foreground notification: title, text, stop action, ongoing, id 1',
      () {
    final reg = _captureService();
    expect(_count(reg, 'TuxunAssist 正在共享屏幕'), 1);
    expect(_count(reg, '对方正在查看您的屏幕，点“停止共享”可立刻断开'), 1);
    expect(_count(reg, '"停止共享", stopPending'), 1);
    expect(_count(reg, '.setOngoing(true)'), 1);
    expect(_count(reg, 'startForeground(1, notification'), 2);
  });

  test('owner alert: id 2, auto-cancel, tap opens the app, one call site',
      () {
    final reg = _mainActivity();
    expect(_count(reg, 'manager.notify(2, notification)'), 1);
    expect(_count(reg, '.setAutoCancel(true)'), 1);
    expect(_count(reg, '.setContentIntent(open)'), 1);
    final dart = File('lib/session_pages.dart').readAsStringSync();
    expect(
        _count(dart,
            "NativeBridge.postOwnerNotification('名单应用被打开', '对方打开了「\$name」，画面已暂停。')"),
        1);
    final bridge = File('lib/native_bridge.dart').readAsStringSync();
    expect(_count(bridge, 'static Future<void> postOwnerNotification('), 1);
  });

  test('host page names the notification stop action', () {
    final dart = File('lib/session_pages.dart').readAsStringSync();
    expect(_count(dart, '通知栏有“停止共享”，随时可断开。'), 1);
  });
}
