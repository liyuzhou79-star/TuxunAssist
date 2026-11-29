import 'package:flutter_test/flutter_test.dart';
import 'package:tuxunassist/native_bridge.dart';

void main() {
  group('shizukuRequestHint', () {
    test('silent when the dialog was shown or already granted', () {
      expect(shizukuRequestHint('requested'), isNull);
      expect(shizukuRequestHint('granted'), isNull);
      expect(shizukuRequestHint('anything-else'), isNull);
    });

    test('denied points the user at Shizuku itself', () {
      final hint = shizukuRequestHint('denied');
      expect(hint, isNotNull);
      expect(hint, contains('Shizuku'));
      expect(hint, contains('授权'));
    });

    test('every failure code gets its own honest hint', () {
      for (final code in <String>[
        'notRunning',
        'notInstalled',
        'unsupported',
        'unavailable',
      ]) {
        expect(shizukuRequestHint(code), isNotNull, reason: code);
      }
      // The hints must not all be the same sentence.
      final hints = <String?>{
        shizukuRequestHint('notRunning'),
        shizukuRequestHint('notInstalled'),
        shizukuRequestHint('unsupported'),
        shizukuRequestHint('unavailable'),
      };
      expect(hints.length, 4);
    });
  });

  group('shizukuStatusLabel', () {
    test('four states have distinct labels', () {
      final labels = <String>{
        shizukuStatusLabel('authorized'),
        shizukuStatusLabel('notAuthorized'),
        shizukuStatusLabel('notRunning'),
        shizukuStatusLabel('notInstalled'),
      };
      expect(labels.length, 4);
    });
  });
}
