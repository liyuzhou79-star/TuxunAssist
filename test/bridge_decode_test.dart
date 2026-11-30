import 'package:flutter_test/flutter_test.dart';
import 'package:tuxunassist/native_bridge.dart';

/// Truth tables for the total bridge-map decoders (v0.6.131).
/// The maps they read are produced by this app's own Kotlin
/// in the same APK, so the wrong-type rows are unreachable
/// today — they pin the failure shape (degrade, never throw)
/// against a future one-sided rename/retype on the bridge.
void main() {
  group('bridgeMapString', () {
    test('a real string passes through', () {
      expect(bridgeMapString(<String, dynamic>{'hostState': 'registered'},
          'hostState'), 'registered');
      expect(
          bridgeMapString(<String, dynamic>{'jpeg': ''}, 'jpeg'), '');
    });

    test('missing key and explicit null read as null', () {
      expect(bridgeMapString(<String, dynamic>{}, 'hostState'), isNull);
      expect(
          bridgeMapString(
              <String, dynamic>{'stopReason': null}, 'stopReason'),
          isNull);
    });

    test('wrong-typed values read as null instead of throwing', () {
      expect(
          bridgeMapString(<String, dynamic>{'hostState': 3}, 'hostState'),
          isNull);
      expect(
          bridgeMapString(
              <String, dynamic>{'hostState': true}, 'hostState'),
          isNull);
      expect(
          bridgeMapString(<String, dynamic>{
            'hostState': <String>['registered']
          }, 'hostState'),
          isNull);
    });
  });

  group('bridgeMapInt', () {
    test('ints and other nums convert', () {
      expect(bridgeMapInt(<String, dynamic>{'frames': 42}, 'frames'), 42);
      expect(bridgeMapInt(<String, dynamic>{'frames': 42.9}, 'frames'), 42);
      expect(bridgeMapInt(<String, dynamic>{'frames': 0}, 'frames'), 0);
    });

    test('missing key and explicit null read as 0', () {
      expect(bridgeMapInt(<String, dynamic>{}, 'frames'), 0);
      expect(bridgeMapInt(<String, dynamic>{'frames': null}, 'frames'), 0);
    });

    test('wrong-typed values read as 0 instead of throwing', () {
      expect(bridgeMapInt(<String, dynamic>{'frames': '42'}, 'frames'), 0);
      expect(bridgeMapInt(<String, dynamic>{'frames': true}, 'frames'), 0);
    });
  });
}
