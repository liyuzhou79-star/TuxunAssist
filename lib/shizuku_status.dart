import 'package:flutter/foundation.dart';

import 'native_bridge.dart';

/// Single source of truth for the Shizuku enhancement status
/// (v0.6.3). Before this, every page queried and cached the status
/// on its own, so pages disagreed and nothing re-checked unless a
/// page happened to refresh. Now every consumer reads [status] from
/// here and listens for changes; [refresh] is called on app resume,
/// when a relevant page is entered, and after a permission request.
class ShizukuStatusService extends ChangeNotifier {
  ShizukuStatusService._();

  static final ShizukuStatusService instance = ShizukuStatusService._();

  String _status = 'unavailable';
  bool _refreshing = false;

  /// One of: notInstalled / notRunning / notAuthorized / authorized
  /// / unavailable.
  String get status => _status;

  bool get isAuthorized => _status == 'authorized';

  /// Re-read the status from the platform. Concurrent calls share
  /// one platform round-trip. Listeners are notified when the value
  /// actually changes.
  Future<void> refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      final next = await NativeBridge.shizukuStatus();
      if (next != _status) {
        _status = next;
        notifyListeners();
      }
    } finally {
      _refreshing = false;
    }
  }
}
