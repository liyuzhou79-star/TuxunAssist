import 'package:shared_preferences/shared_preferences.dart';

/// User settings persisted locally. Every value here is wired to a real
/// behaviour; there are no decorative switches.
class AppSettings {
  static const String _kDeviceName = 'device_name';
  static const String _kStreamWidth = 'stream_width';
  static const String _kKeepScreenOn = 'keep_screen_on';
  static const String _kShizukuPrompt = 'shizuku_prompt_on_launch';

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
