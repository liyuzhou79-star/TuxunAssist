import 'package:flutter_test/flutter_test.dart';
import 'package:tuxunassist/lan_session.dart';

/// The pause-reason composition (v0.6.205): the host's pause
/// state is a set of reasons and the stream is live only
/// when the set is empty. All eight combinations are pinned
/// so a resume that clears only its own reason can never
/// accidentally unpause another.
void main() {
  group('pauseReasons', () {
    test('empty when nothing applies', () {
      expect(
        pauseReasons(
            ownerPaused: false, sensitivePaused: false, captureRevoked: false),
        isEmpty,
      );
    });

    test('single reasons', () {
      expect(
        pauseReasons(
            ownerPaused: true, sensitivePaused: false, captureRevoked: false),
        <PauseReason>{PauseReason.owner},
      );
      expect(
        pauseReasons(
            ownerPaused: false, sensitivePaused: true, captureRevoked: false),
        <PauseReason>{PauseReason.sensitive},
      );
      expect(
        pauseReasons(
            ownerPaused: false, sensitivePaused: false, captureRevoked: true),
        <PauseReason>{PauseReason.captureRevoked},
      );
    });

    test('pairs compose', () {
      expect(
        pauseReasons(
            ownerPaused: true, sensitivePaused: true, captureRevoked: false),
        <PauseReason>{PauseReason.owner, PauseReason.sensitive},
      );
      expect(
        pauseReasons(
            ownerPaused: true, sensitivePaused: false, captureRevoked: true),
        <PauseReason>{PauseReason.owner, PauseReason.captureRevoked},
      );
      expect(
        pauseReasons(
            ownerPaused: false, sensitivePaused: true, captureRevoked: true),
        <PauseReason>{PauseReason.sensitive, PauseReason.captureRevoked},
      );
    });

    test('the original three compose', () {
      expect(
        pauseReasons(
            ownerPaused: true, sensitivePaused: true, captureRevoked: true),
        <PauseReason>{
          PauseReason.owner,
          PauseReason.sensitive,
          PauseReason.captureRevoked,
        },
      );
    });

    test('the listed reason (v0.6.206) composes with the rest', () {
      expect(
        pauseReasons(
            ownerPaused: false,
            sensitivePaused: false,
            captureRevoked: false,
            appHidden: true),
        <PauseReason>{PauseReason.listed},
      );
      expect(
        pauseReasons(
            ownerPaused: true,
            sensitivePaused: true,
            captureRevoked: true,
            appHidden: true),
        PauseReason.values.toSet(),
      );
      // And input stays dropped on the listed reason alone.
      expect(
        hostInputPaused(
            sensitivePaused: false, captureRevoked: false, appHidden: true),
        isTrue,
      );
    });
  });

  group('hostInputPaused', () {
    test('false only when the set is empty', () {
      expect(
        hostInputPaused(
            ownerPaused: false, sensitivePaused: false, captureRevoked: false),
        isFalse,
      );
      expect(
        hostInputPaused(
            ownerPaused: true, sensitivePaused: false, captureRevoked: false),
        isTrue,
      );
      expect(
        hostInputPaused(
            ownerPaused: false, sensitivePaused: true, captureRevoked: false),
        isTrue,
      );
      expect(
        hostInputPaused(
            ownerPaused: false, sensitivePaused: false, captureRevoked: true),
        isTrue,
      );
    });

    test('the owner parameter defaults off (pre-v0.6.205 call shape)', () {
      // The two original call sites passed only the automatic
      // reasons; the default keeps that shape meaning what it
      // always meant.
      expect(
        hostInputPaused(sensitivePaused: false, captureRevoked: false),
        isFalse,
      );
      expect(
        hostInputPaused(sensitivePaused: true, captureRevoked: false),
        isTrue,
      );
    });
  });
}
