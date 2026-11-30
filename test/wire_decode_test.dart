import 'package:flutter_test/flutter_test.dart';
import 'package:tuxunassist/lan_session.dart';

/// Truth tables for the total wire-message field readers
/// (v0.6.132). Unlike the bridge maps (same-APK producer),
/// wire fields come from a foreign build, so the
/// wrong-type rows here are genuinely reachable inputs:
/// each one must degrade to the reader's fallback instead
/// of throwing into the per-message containment and taking
/// sibling fields, replies, or already-mutated state down
/// with it.
void main() {
  group('msgString', () {
    test('a real string passes through', () {
      expect(msgString(<String, dynamic>{'name': 'Pixel'}, 'name'), 'Pixel');
      expect(msgString(<String, dynamic>{'code': ''}, 'code'), '');
    });

    test('missing key and explicit null read as null', () {
      expect(msgString(<String, dynamic>{}, 'name'), isNull);
      expect(msgString(<String, dynamic>{'name': null}, 'name'), isNull);
    });

    test('wrong-typed values read as null instead of throwing', () {
      expect(msgString(<String, dynamic>{'name': 42}, 'name'), isNull);
      expect(msgString(<String, dynamic>{'fp': true}, 'fp'), isNull);
      expect(
          msgString(<String, dynamic>{
            'code': <String>['1', '2']
          }, 'code'),
          isNull);
    });
  });

  group('msgNum', () {
    test('ints and doubles pass through for the caller guard', () {
      expect(msgNum(<String, dynamic>{'w': 1080}, 'w'), 1080);
      expect(msgNum(<String, dynamic>{'h': 2400.5}, 'h'), 2400.5);
      // Zero/negative pass too: believability is frameDimOr's
      // call, not the reader's.
      expect(msgNum(<String, dynamic>{'w': 0}, 'w'), 0);
    });

    test('missing, null and wrong-typed read as null', () {
      expect(msgNum(<String, dynamic>{}, 'w'), isNull);
      expect(msgNum(<String, dynamic>{'w': null}, 'w'), isNull);
      // The v0.6.132 frame case: a string dimension must reach
      // frameDimOr as null (keep the last good size), never
      // throw ahead of it.
      expect(msgNum(<String, dynamic>{'w': '1080'}, 'w'), isNull);
      expect(frameDimOr(msgNum(<String, dynamic>{'w': '1080'}, 'w'), 720),
          720);
    });
  });

  group('msgInt', () {
    test('ints and other nums convert', () {
      expect(msgInt(<String, dynamic>{'size': 2048}, 'size'), 2048);
      expect(msgInt(<String, dynamic>{'size': 2048.9}, 'size'), 2048);
    });

    test('missing, null and wrong-typed read as 0', () {
      expect(msgInt(<String, dynamic>{}, 'size'), 0);
      expect(msgInt(<String, dynamic>{'size': null}, 'size'), 0);
      // A wrong-typed size lands on the offer check's size <= 0
      // immediate-refusal path, not on a silent drop.
      expect(msgInt(<String, dynamic>{'size': '2048'}, 'size'), 0);
    });
  });
}
