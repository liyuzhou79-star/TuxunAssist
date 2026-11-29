import 'package:flutter/foundation.dart';

import 'native_bridge.dart';

/// Single source of truth for the Root enhancement status (v0.6.4),
/// mirroring the Shizuku status service: every page reads this one
/// object instead of querying (and caching) its own copy.
///
/// Status codes: notRooted / notAuthorized / authorized /
/// unavailable. Refreshing is passive — it never executes su on the
/// native side; only the permissions-page button does that.
class RootStatusService extends ChangeNotifier {
  RootStatusService._();

  static final RootStatusService instance = RootStatusService._();

  String _status = 'unavailable';
  Future<void>? _inFlight;

  String get status => _status;

  /// Re-checks natively; concurrent calls share one query, and
  /// listeners are notified only when the value actually changed.
  Future<void> refresh() {
    final running = _inFlight;
    if (running != null) return running;
    final future = () async {
      final next = await NativeBridge.rootStatus();
      if (next != _status) {
        _status = next;
        notifyListeners();
      }
    }();
    _inFlight = future;
    future.whenComplete(() {
      if (identical(_inFlight, future)) _inFlight = null;
    });
    return future;
  }
}

/// Display label for a root status code.
String rootStatusLabel(String code) {
  switch (code) {
    case 'notRooted':
      return '未检测到 Root';
    case 'notAuthorized':
      return '已 Root 未授权';
    case 'authorized':
      return '已授权';
    default:
      return '不可用';
  }
}

/// The injection tier that would actually serve a gesture now.
String effectiveTierLabel(String rootStatus, String shizukuStatus) {
  if (rootStatus == 'authorized') return 'Root 注入';
  if (shizukuStatus == 'authorized') return 'Shizuku 注入';
  return '无障碍';
}
