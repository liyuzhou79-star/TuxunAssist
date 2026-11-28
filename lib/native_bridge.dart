import 'package:flutter/services.dart';

/// Thin bridge to the Kotlin side: MediaProjection capture service and
/// AccessibilityService state/gestures. Every method degrades to a safe
/// default when the platform side is missing (e.g. in widget tests).
class NativeBridge {
  static const MethodChannel _channel =
      MethodChannel('com.tuxunassist/bridge');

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
      return await _channel.invokeMethod<bool>('accessibilityEnabled') ??
          false;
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
}
