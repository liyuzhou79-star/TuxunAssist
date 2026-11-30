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

  group('shizukuShowOpenApp', () {
    test('shown only when Shizuku is not running or not installed', () {
      expect(shizukuShowOpenApp('notRunning'), isTrue);
      expect(shizukuShowOpenApp('notInstalled'), isTrue);
    });

    test('hidden when a better action already exists', () {
      // notAuthorized already offers 请求授权 on the same card.
      expect(shizukuShowOpenApp('notAuthorized'), isFalse);
      expect(shizukuShowOpenApp('authorized'), isFalse);
      expect(shizukuShowOpenApp('unavailable'), isFalse);
    });
  });

  group('shizukuLaunchPromptWanted (v0.6.106)', () {
    test('asks only when running but not authorized, switch on', () {
      expect(shizukuLaunchPromptWanted('notAuthorized', true), isTrue);
    });

    test('the switch off silences even the trigger state', () {
      expect(shizukuLaunchPromptWanted('notAuthorized', false), isFalse);
    });

    test('every other status stays silent', () {
      for (final s in [
        'authorized',
        'notRunning',
        'notInstalled',
        'unavailable',
        'anything-else',
      ]) {
        expect(shizukuLaunchPromptWanted(s, true), isFalse, reason: s);
        expect(shizukuLaunchPromptWanted(s, false), isFalse, reason: s);
      }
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
