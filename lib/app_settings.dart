import 'package:shared_preferences/shared_preferences.dart';

/// User settings persisted locally. Every value here is wired to a real
/// behaviour; there are no decorative switches.
class AppSettings {
  static const String _kDeviceName = 'device_name';
  static const String _kStreamWidth = 'stream_width';
  static const String _kKeepScreenOn = 'keep_screen_on';
  static const String _kShizukuPrompt = 'shizuku_prompt_on_launch';
  static const String _kHiddenAppsMode = 'hidden_apps_mode';
  static const String _kHiddenAppsPackages = 'hidden_apps_packages';
  static const String _kHiddenAppsAutoHome = 'hidden_apps_auto_home';
  static const String _kAppLockEnabled = 'app_lock_enabled';
  static const String _kAppLockPin = 'app_lock_pin';

  /// Display name shown to the other side. Empty = system device name.
  /// All four getters are total (v0.6.149): a stored value of
  /// the wrong type makes the platform getter itself throw,
  /// and getInstance can fail at the platform — either reads
  /// as "unset" (the documented default) instead of an
  /// uncaught error at the many call sites.
  static Future<String> deviceName() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_kDeviceName) ?? '';
    } catch (_) {
      return '';
    }
  }

  static Future<void> setDeviceName(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kDeviceName, value.trim());
  }

  /// Target width (px) of streamed frames: 480 / 540 / 720.
  static Future<int> streamWidth() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt(_kStreamWidth) ?? 540;
    } catch (_) {
      return 540;
    }
  }

  static Future<void> setStreamWidth(int value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kStreamWidth, value);
  }

  /// Keep the screen awake while a session page is open.
  static Future<bool> keepScreenOn() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_kKeepScreenOn) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> setKeepScreenOn(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kKeepScreenOn, value);
  }

  /// Ask at app launch whether to connect Shizuku, when it is
  /// running but this app is not authorized yet (v0.6.3).
  static Future<bool> shizukuPromptOnLaunch() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_kShizukuPrompt) ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> setShizukuPromptOnLaunch(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kShizukuPrompt, value);
  }

  /// Invisible-apps list mode (v0.6.206): 'black' (listed
  /// apps are hidden; the default) or 'white' (only listed
  /// apps stream). Anything else stored reads as 'black'.
  /// Total like the other getters: the host's per-tick
  /// visibility decision reads this, so a damaged store
  /// must degrade to the default, never throw.
  static Future<String> hiddenAppsMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_kHiddenAppsMode) == 'white' ? 'white' : 'black';
    } catch (_) {
      return 'black';
    }
  }

  static Future<void> setHiddenAppsMode(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _kHiddenAppsMode, value == 'white' ? 'white' : 'black');
  }

  /// The owner's invisible-apps package list (v0.6.206).
  /// Local only: it is never sent to the peer in any form.
  static Future<List<String>> hiddenAppsPackages() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getStringList(_kHiddenAppsPackages) ?? const <String>[];
    } catch (_) {
      return const <String>[];
    }
  }

  static Future<void> setHiddenAppsPackages(List<String> value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kHiddenAppsPackages, value);
  }

  /// Press Home once when a listed app is opened during a
  /// session (v0.6.206, default off).
  static Future<bool> hiddenAppsAutoHome() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_kHiddenAppsAutoHome) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> setHiddenAppsAutoHome(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kHiddenAppsAutoHome, value);
  }

  /// App lock on/off (v0.6.207). Total like the others: the
  /// lock gate reads this at startup, so a damaged store
  /// reads as off rather than crashing the first frame.
  static Future<bool> appLockEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_kAppLockEnabled) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> setAppLockEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kAppLockEnabled, value);
  }

  /// The stored PIN verifier for the app lock (v0.6.207):
  /// 'salt:sha256' as produced by pinHash — never the PIN
  /// itself. Empty means no PIN has been set.
  static Future<String> appLockPin() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_kAppLockPin) ?? '';
    } catch (_) {
      return '';
    }
  }

  static Future<void> setAppLockPin(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kAppLockPin, value);
  }

  /// Settings-page label for a stream width (v0.6.27, used by
  /// the diagnostics snapshot): the segment name plus the px
  /// value; unknown widths fall back to the raw value.
  static String streamQualityLabel(int width) {
    switch (width) {
      case 480:
        return '流畅（480）';
      case 540:
        return '标准（540）';
      case 720:
        return '清晰（720）';
      default:
        return '$width';
    }
  }

  /// Effective display name: custom name if set, else [systemName].
  static Future<String> effectiveDeviceName(String systemName) async {
    final custom = await deviceName();
    return custom.isEmpty ? systemName : custom;
  }
}
