import 'dart:async';

import 'package:flutter/services.dart';

/// Thin bridge to the Kotlin side: MediaProjection capture service and
/// AccessibilityService state/gestures. Every method degrades to a safe
/// default when the platform side is missing (e.g. in widget tests).
class NativeBridge {
  static const MethodChannel _channel = MethodChannel('com.tuxunassist/bridge');

  static Future<bool> requestCapture() async {
    try {
      return await _channel.invokeMethod<bool>('requestCapture') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<void> stopCapture() async {
    try {
      await _channel.invokeMethod<void>('stopCapture');
    } on PlatformException {
      // ignore
    } on MissingPluginException {
      // ignore
    }
  }

  static Future<Map<String, dynamic>> captureStatus() async {
    try {
      final res =
          await _channel.invokeMapMethod<String, dynamic>('captureStatus');
      return res ?? <String, dynamic>{'running': false, 'frames': 0};
    } on PlatformException {
      return <String, dynamic>{'running': false, 'frames': 0};
    } on MissingPluginException {
      return <String, dynamic>{'running': false, 'frames': 0};
    }
  }

  static Future<bool> accessibilityEnabled() async {
    try {
      return await _channel.invokeMethod<bool>('accessibilityEnabled') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<void> openAccessibilitySettings() async {
    try {
      await _channel.invokeMethod<void>('openAccessibilitySettings');
    } on PlatformException {
      // ignore
    } on MissingPluginException {
      // ignore
    }
  }

  static Future<bool> testTap() async {
    try {
      return await _channel.invokeMethod<bool>('testTap') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Latest captured frame: {jpeg: base64 String?, width, height, frames}.
  static Future<Map<String, dynamic>> captureFrame() async {
    try {
      final res =
          await _channel.invokeMapMethod<String, dynamic>('captureFrame');
      return res ?? <String, dynamic>{};
    } on PlatformException {
      return <String, dynamic>{};
    } on MissingPluginException {
      return <String, dynamic>{};
    }
  }

  static Future<bool> dispatchTap(double x, double y) async {
    try {
      return await _channel.invokeMethod<bool>(
              'dispatchTap', <String, dynamic>{'x': x, 'y': y}) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<bool> dispatchSwipe(
      double x1, double y1, double x2, double y2, int durationMs) async {
    try {
      return await _channel.invokeMethod<bool>(
              'dispatchSwipe', <String, dynamic>{
            'x1': x1,
            'y1': y1,
            'x2': x2,
            'y2': y2,
            'durationMs': durationMs
          }) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// System key for the controller quick-action bar (v0.4.5):
  /// 'back' / 'home' / 'recents'. Shizuku injection first when
  /// authorized, accessibility global action as the fallback.
  static Future<bool> dispatchKey(String key) async {
    try {
      return await _channel.invokeMethod<bool>(
              'dispatchKey', <String, dynamic>{'key': key}) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Set the streamed frame width (Settings: 480 / 540 / 720).
  static Future<void> setStreamWidth(int width) async {
    try {
      await _channel.invokeMethod<void>(
          'setStreamWidth', <String, dynamic>{'width': width});
    } on PlatformException {
      // ignore
    } on MissingPluginException {
      // ignore
    }
  }

  /// Keep the activity window awake (Settings toggle, session pages).
  static Future<void> setKeepScreenOn(bool on) async {
    try {
      await _channel
          .invokeMethod<void>('setKeepScreenOn', <String, dynamic>{'on': on});
    } on PlatformException {
      // ignore
    } on MissingPluginException {
      // ignore
    }
  }

  static Future<bool> _boolMethod(String method) async {
    try {
      return await _channel.invokeMethod<bool>(method) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<void> _voidMethod(String method) async {
    try {
      await _channel.invokeMethod<void>(method);
    } on PlatformException {
      // ignore
    } on MissingPluginException {
      // ignore
    }
  }

  /// Special permissions (Permissions page group). The app only detects
  /// and deep-links; the user flips every switch in system settings.
  static Future<bool> overlayGranted() => _boolMethod('overlayGranted');

  /// Necessary-permission states for the permissions page (v0.6.3).
  static Future<bool> notificationsEnabled() =>
      _boolMethod('notificationsEnabled');
  static Future<bool> nearbyGranted() => _boolMethod('nearbyGranted');
  static Future<bool> cameraGranted() => _boolMethod('cameraGranted');

  static Future<void> openNotificationSettings() async {
    try {
      await _channel.invokeMethod<void>('openNotificationSettings');
    } on PlatformException {
      // ignore
    } on MissingPluginException {
      // ignore
    }
  }

  /// This app's system details page (where runtime permissions for
  /// nearby devices / camera are managed).
  static Future<void> openAppSettings() async {
    try {
      await _channel.invokeMethod<void>('openAppSettings');
    } on PlatformException {
      // ignore
    } on MissingPluginException {
      // ignore
    }
  }

  static Future<void> openOverlaySettings() =>
      _voidMethod('openOverlaySettings');
  static Future<bool> batteryOptIgnored() => _boolMethod('batteryOptIgnored');
  static Future<void> openBatterySettings() =>
      _voidMethod('openBatterySettings');
  static Future<bool> usageAccessGranted() => _boolMethod('usageAccessGranted');
  static Future<void> openUsageSettings() => _voidMethod('openUsageSettings');

  /// Foreground package name (needs usage access), or null.
  static Future<String?> foregroundPackage() async {
    try {
      return await _channel.invokeMethod<String>('foregroundPackage');
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Launchable apps for the invisible-apps picker
  /// (v0.6.206): maps with 'package' and 'label', sorted by
  /// label natively, this app excluded. Visibility comes
  /// from the manifest's MAIN/LAUNCHER <queries> entry
  /// only — the app never asks for QUERY_ALL_PACKAGES.
  /// Total: any failure reads as an empty list.
  static Future<List<Map<String, String>>> installedApps() async {
    try {
      final r = await _channel.invokeMethod<List<dynamic>>('installedApps');
      if (r == null) return const <Map<String, String>>[];
      return r
          .whereType<Map<dynamic, dynamic>>()
          .map((m) => <String, String>{
                'package': m['package']?.toString() ?? '',
                'label': m['label']?.toString() ?? '',
              })
          .where((m) => m['package']!.isNotEmpty)
          .toList();
    } on PlatformException {
      return const <Map<String, String>>[];
    } on MissingPluginException {
      return const <Map<String, String>>[];
    }
  }

  /// App icons for the invisible-apps picker (v0.6.313):
  /// one batch call, package -> PNG bytes. Per-package
  /// failure reads as that package missing from the map
  /// (Dart shows its placeholder); a channel failure
  /// reads as an empty map. Total, like installedApps.
  static Future<Map<String, Uint8List>> appIcons(
      List<String> packages) async {
    try {
      final r = await _channel.invokeMethod<Map<dynamic, dynamic>>(
          'appIcons', <String, dynamic>{'packages': packages});
      if (r == null) return const <String, Uint8List>{};
      final out = <String, Uint8List>{};
      for (final entry in r.entries) {
        final bytes = entry.value;
        if (bytes is Uint8List) out[entry.key.toString()] = bytes;
      }
      return out;
    } on PlatformException {
      return const <String, Uint8List>{};
    } on MissingPluginException {
      return const <String, Uint8List>{};
    }
  }

  /// Posts the owner-only restricted-app notification
  /// (v0.6.206) on its own channel: it lives only on the
  /// assisted phone and is the after-the-fact record next
  /// to the in-session popup. Best effort — a missing
  /// notification permission drops it silently, the popup
  /// and the history count still land.
  static Future<void> postOwnerNotification(String title, String body) async {
    try {
      await _channel.invokeMethod<void>('postOwnerNotification',
          <String, dynamic>{'title': title, 'body': body});
    } on PlatformException {
      // best effort only
    } on MissingPluginException {
      // not on this platform
    }
  }

  /// Whether a strong biometric is enrolled and usable
  /// (v0.6.207, app lock). False below Android 9 and when
  /// nothing is enrolled — the lock then offers PIN only.
  static Future<bool> biometricAvailable() async {
    try {
      return await _channel.invokeMethod<bool>('biometricAvailable') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Runs the system biometric prompt (v0.6.207) and
  /// reports the outcome as a string: 'ok', 'cancel'
  /// (the user backed out) or 'unavailable' (no hardware,
  /// not enrolled, or an error). The app PIN is the
  /// in-app fallback; the system credential is never
  /// offered as an alternative inside the prompt.
  static Future<String> authenticateBiometric() async {
    try {
      return await _channel.invokeMethod<String>('authenticateBiometric') ??
          'unavailable';
    } on PlatformException {
      return 'unavailable';
    } on MissingPluginException {
      return 'unavailable';
    }
  }

  /// Shizuku enhancement status code: notInstalled / notRunning /
  /// notAuthorized / authorized / unavailable.
  static Future<String> shizukuStatus() async {
    try {
      return await _channel.invokeMethod<String>('shizukuStatus') ??
          'unavailable';
    } on PlatformException {
      return 'unavailable';
    } on MissingPluginException {
      return 'unavailable';
    }
  }

  /// Ask Shizuku for permission; returns the native result code
  /// (v0.6.9): granted / requested / denied / notRunning /
  /// notInstalled / unsupported / unavailable. Use
  /// [shizukuRequestHint] to turn a code into a user hint.
  static Future<String> requestShizukuPermission() async {
    try {
      return await _channel.invokeMethod<String>('requestShizukuPermission') ??
          'unavailable';
    } on PlatformException {
      return 'unavailable';
    } on MissingPluginException {
      return 'unavailable';
    }
  }

  /// Root tier status code (v0.6.4): notRooted / notAuthorized /
  /// authorized / unavailable. Passive: never executes su natively.
  static Future<String> rootStatus() async {
    try {
      return await _channel.invokeMethod<String>('rootStatus') ?? 'unavailable';
    } on PlatformException {
      return 'unavailable';
    } on MissingPluginException {
      return 'unavailable';
    }
  }

  /// Runs the one user-tapped `su -c id` verification natively.
  /// True only when the root manager granted it (uid=0).
  static Future<bool> requestRootAccess() => _boolMethod('requestRootAccess');

  /// One-tap grant of a special permission via a fixed root command
  /// (which: overlay / usage / battery). Permissions page only.
  static Future<bool> rootGrantSpecial(String which) async {
    try {
      return await _channel.invokeMethod<bool>(
            'rootGrantSpecial',
            <String, Object>{'which': which},
          ) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Starts Shizuku via root (fixed starter candidates natively).
  /// True only when the Shizuku service actually answers after.
  static Future<bool> startShizukuViaRoot() =>
      _boolMethod('startShizukuViaRoot');

  /// Opens the Shizuku app itself (v0.6.11) so the user can start
  /// its service there. False when it cannot be launched (not
  /// installed / no launcher entry).
  static Future<bool> openShizukuApp() => _boolMethod('openShizukuApp');

  /// Save a received in-session file (base64) into the app-specific
  /// received/ folder (v0.4.8). Returns the saved path, or null.
  static Future<String?> saveReceivedFile(String name, String data) async {
    try {
      return await _channel.invokeMethod<String>(
          'saveReceivedFile', <String, dynamic>{'name': name, 'data': data});
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Speak text with the system TTS engine (pairing code readout,
  /// v0.5.6). False only when the platform call itself fails; a
  /// phone with no TTS engine may still stay silent.
  static Future<bool> speakText(String text) async {
    try {
      return await _channel.invokeMethod<bool>(
              'speakText', <String, dynamic>{'text': text}) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Share a received in-session file through the system share
  /// sheet (v0.5.3). The native side only shares files inside the
  /// app-specific received/ folder.
  static Future<bool> shareFile(String path) async {
    try {
      return await _channel.invokeMethod<bool>(
              'shareFile', <String, dynamic>{'path': path}) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Open the system share sheet with plain text (pairing code share).
  /// The user picks the target in the system UI; the app never sends
  /// anything itself.
  static Future<void> shareText(String text) async {
    try {
      await _channel
          .invokeMethod<void>('shareText', <String, dynamic>{'text': text});
    } on PlatformException {
      // ignore
    } on MissingPluginException {
      // ignore
    }
  }

  static Future<String> deviceName() async {
    try {
      return await _channel.invokeMethod<String>('deviceName') ?? 'Android';
    } on PlatformException {
      return 'Android';
    } on MissingPluginException {
      return 'Android';
    }
  }

  static Future<String?> localIp() async {
    try {
      return await _channel.invokeMethod<String>('localIp');
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Takes the pending 扫码报号 deep link (v0.6.204), if the
  /// app was opened through one: a map with 'ip' (and 'port',
  /// informational only), or null. Taking clears it natively,
  /// so a link is consumed exactly once; validation of the
  /// address itself is the caller's (joinLinkIp).
  static Future<Map<String, dynamic>?> takePendingJoinLink() async {
    try {
      final r = await _channel
          .invokeMethod<Map<dynamic, dynamic>>('takePendingJoinLink');
      if (r == null) return null;
      return r.map((k, v) => MapEntry(k.toString(), v));
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Takes the floating stop bar's menu request (v0.6.205):
  /// true exactly once per bar tap. The tap itself already
  /// froze native input dispatch (see setOverlayInputFrozen);
  /// this only hands the "open the stop menu" intent to Dart.
  static Future<bool> takeStopMenuRequest() async {
    try {
      final r = await _channel.invokeMethod<bool>('takeStopMenuRequest');
      return r ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Sets the native input freeze the floating bar's tap
  /// raises on its own (v0.6.205): while set, the dispatch
  /// bridge entries refuse and the frame slot reads empty.
  /// Dart clears it when the stop menu resolves; the in-app
  /// menu path never sets it (its freeze is Dart-side).
  static Future<void> setOverlayInputFrozen(bool frozen) async {
    try {
      await _channel.invokeMethod<void>(
          'setOverlayInputFrozen', <String, dynamic>{'frozen': frozen});
    } on PlatformException {
      // best effort: the Dart-side wire drop still applies
    } on MissingPluginException {
      // not on this platform
    }
  }

  /// Switches the floating stop bar's face (v0.6.205):
  /// paused shows 已暂停 · 点按恢复. Driven by Dart from the
  /// same owner-pause state that drives the wire message, so
  /// the bar and the controller's face never disagree.
  static Future<void> setOverlayPaused(bool paused) async {
    try {
      await _channel.invokeMethod<void>(
          'setOverlayPaused', <String, dynamic>{'paused': paused});
    } on PlatformException {
      // best effort only: the bar is an enhancement
    } on MissingPluginException {
      // not on this platform
    }
  }

  static Future<Map<String, int>> screenSize() async {
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>('screenSize');
      return <String, int>{
        'width': bridgeMapInt(res ?? <String, dynamic>{}, 'width'),
        'height': bridgeMapInt(res ?? <String, dynamic>{}, 'height'),
      };
    } on PlatformException {
      return <String, int>{'width': 0, 'height': 0};
    } on MissingPluginException {
      return <String, int>{'width': 0, 'height': 0};
    }
  }

  /// NSD link status for the host/discovery status lines and the
  /// on-device self-check (see INTERACTION.md discovery fix card).
  static Future<Map<String, dynamic>> nsdStatus() async {
    try {
      final r = await _channel.invokeMethod<Map<dynamic, dynamic>>('nsdStatus');
      if (r == null) return <String, dynamic>{};
      return r.map((k, v) => MapEntry(k.toString(), v));
    } on PlatformException {
      return <String, dynamic>{};
    } on MissingPluginException {
      return <String, dynamic>{};
    }
  }

  static Future<void> startNsdHost([String? serviceName]) async {
    try {
      await _channel.invokeMethod<void>(
          'startNsdHost', <String, dynamic>{'name': serviceName});
    } on PlatformException {
      // ignore
    } on MissingPluginException {
      // ignore
    }
  }

  static Future<void> stopNsdHost() async {
    try {
      await _channel.invokeMethod<void>('stopNsdHost');
    } on PlatformException {
      // ignore
    } on MissingPluginException {
      // ignore
    }
  }

  static Future<void> startDiscovery() async {
    try {
      await _channel.invokeMethod<void>('startDiscovery');
    } on PlatformException {
      // ignore
    } on MissingPluginException {
      // ignore
    }
  }

  static Future<void> stopDiscovery() async {
    try {
      await _channel.invokeMethod<void>('stopDiscovery');
    } on PlatformException {
      // ignore
    } on MissingPluginException {
      // ignore
    }
  }

  static const EventChannel _nsdChannel = EventChannel('com.tuxunassist/nsd');

  /// Discovery events from the Kotlin NSD bridge:
  /// {type: found, name, host, port} / {type: lost, name}.
  /// The transform is total (v0.6.131): a non-map event
  /// becomes an empty map, which the listener ignores (its
  /// type matches nothing) — the old `as Map` cast would
  /// have pushed a TypeError into the stream, and the sole
  /// listener registers no onError, so it surfaced as an
  /// unhandled async error.
  static Stream<Map<String, dynamic>> get nsdEvents {
    return _nsdChannel.receiveBroadcastStream().map(
        (e) => e is Map ? Map<String, dynamic>.from(e) : <String, dynamic>{});
  }
}

/// Total string reader for a Kotlin-produced bridge map
/// (v0.6.131): the value only when it really is a String,
/// null for a missing key or a wrong-typed value. Replaces
/// the `as String?` casts that used to read bridge maps —
/// same failure class as the v0.6.130 QR fix: a cast throws
/// TypeError (red screen inside a build getter, unhandled
/// async error inside a stream listener), a type check
/// degrades to the reader's existing null handling. The
/// producer is this app's own Kotlin in the same APK, so a
/// wrong type is unreachable today; this pins the readers
/// against a future one-sided rename/retype on either side
/// of the bridge. Truth table pinned by unit tests.
String? bridgeMapString(Map<String, dynamic> map, String key) {
  final v = map[key];
  return v is String ? v : null;
}

/// Total int reader for a Kotlin-produced bridge map
/// (v0.6.131), twin of [bridgeMapString]: any num converts,
/// a missing key or a wrong-typed value reads as 0 — the
/// fallback every former `as num?` site already used.
int bridgeMapInt(Map<String, dynamic> map, String key) {
  final v = map[key];
  return v is num ? v.toInt() : 0;
}

/// One-line user hint for a Shizuku permission-request result
/// code (v0.6.9), or null when there is nothing to explain (the
/// dialog was shown, or permission is already granted).
String? shizukuRequestHint(String code) {
  switch (code) {
    case 'denied':
      return '之前拒绝过授权，请在 Shizuku 里给 TuxunAssist 授权。';
    case 'notRunning':
      return 'Shizuku 还没启动，先打开 Shizuku 把它启动。';
    case 'notInstalled':
      return '这台手机还没装 Shizuku。';
    case 'unsupported':
      return 'Shizuku 版本太旧，请先更新 Shizuku。';
    case 'unavailable':
      return '暂时连不上 Shizuku，请稍后再试。';
    default:
      return null;
  }
}

/// Whether the permissions Shizuku card shows the 打开 Shizuku
/// action (v0.6.11): only while Shizuku cannot be used yet and
/// opening its app is the user's next step. When the status is
/// notAuthorized the card already offers 请求授权 instead, and
/// authorized needs nothing.
bool shizukuShowOpenApp(String status) =>
    status == 'notRunning' || status == 'notInstalled';

/// Whether the launch-time prompt offers to connect Shizuku
/// (v0.6.3, extracted v0.6.106): only when Shizuku is running
/// but this app is not authorized yet, and only when the user
/// left the settings switch on. Every other status stays
/// silent — authorized needs nothing, notRunning/notInstalled
/// cannot be fixed from a launch dialog, unavailable says
/// nothing true. The truth table is pinned by unit tests so a
/// future edit cannot quietly widen the trigger set.
bool shizukuLaunchPromptWanted(String status, bool switchOn) =>
    switchOn && status == 'notAuthorized';

/// Chinese label for the capture service's last stop reason
/// (v0.6.86, diagnostics): 'user' stops came from the
/// notification / floating bar, 'revoked' from the system
/// taking the projection back. Anything else — including a
/// missing value before the first stop — reads as none.
String captureStopReasonLabel(Object? code) {
  switch (code) {
    case 'user':
      return '用户停止';
    case 'revoked':
      return '系统停止';
    default:
      return '无';
  }
}

/// Short Chinese label for a Shizuku status code.
String shizukuStatusLabel(String code) {
  switch (code) {
    case 'authorized':
      return '已授权';
    case 'notAuthorized':
      return '未授权';
    case 'notRunning':
      return '未运行';
    case 'notInstalled':
      return '未安装';
    default:
      return '不可用';
  }
}
