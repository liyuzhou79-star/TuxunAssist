import 'package:shared_preferences/shared_preferences.dart';

/// User settings persisted locally. Every value here is wired to a real
/// behaviour; there are no decorative switches.
class AppSettings {
  static const String _kDeviceName = 'device_name';
  static const String _kStreamWidth = 'stream_width';
  static const String _kKeepScreenOn = 'keep_screen_on';
  static const String _kShizukuPrompt = 'shizuku_prompt_on_launch';

  /// Display name shown to the other side. Empty = system device name.
  static Future<String> deviceName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kDeviceName) ?? '';
  }

  static Future<void> setDeviceName(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kDeviceName, value.trim());
  }

  /// Target width (px) of streamed frames: 480 / 540 / 720.
  static Future<int> streamWidth() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_kStreamWidth) ?? 540;
  }

  static Future<void> setStreamWidth(int value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kStreamWidth, value);
  }

  /// Keep the screen awake while a session page is open.
  static Future<bool> keepScreenOn() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kKeepScreenOn) ?? false;
  }

  static Future<void> setKeepScreenOn(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kKeepScreenOn, value);
  }

  /// Ask at app launch whether to connect Shizuku, when it is
  /// running but this app is not authorized yet (v0.6.3).
  static Future<bool> shizukuPromptOnLaunch() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kShizukuPrompt) ?? true;
  }

  static Future<void> setShizukuPromptOnLaunch(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kShizukuPrompt, value);
  }

  /// Effective display name: custom name if set, else [systemName].
  static Future<String> effectiveDeviceName(String systemName) async {
    final custom = await deviceName();
    return custom.isEmpty ? systemName : custom;
  }
}
