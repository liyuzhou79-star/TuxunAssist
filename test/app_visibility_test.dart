import 'package:flutter_test/flutter_test.dart';
import 'package:tuxunassist/app_visibility.dart';

/// The invisible-apps decision (v0.6.206): mode × package
/// matrix, with the built-in payment/banking baseline
/// enforced in both modes and this app always exempt.
void main() {
  const alipay = 'com.eg.android.AlipayGphone';
  const bank = 'com.icbc';
  const game = 'com.example.game';
  const chat = 'com.example.chat';
  const launcher = 'com.android.launcher';

  group('no read, no guess', () {
    test('null and empty package names are visible', () {
      expect(
        hiddenReasonFor(
            packageName: null,
            whitelistMode: false,
            listedPackages: const <String>{}),
        HiddenReason.none,
      );
      expect(
        hiddenReasonFor(
            packageName: '',
            whitelistMode: true,
            listedPackages: const <String>{}),
        HiddenReason.none,
      );
    });
  });

  group('built-in baseline wins in both modes', () {
    test('blacklist mode: sensitive is builtin even unlisted', () {
      expect(
        hiddenReasonFor(
            packageName: alipay,
            whitelistMode: false,
            listedPackages: const <String>{}),
        HiddenReason.builtin,
      );
    });

    test('whitelist mode: sensitive not on the list is still builtin', () {
      expect(
        hiddenReasonFor(
            packageName: bank,
            whitelistMode: true,
            listedPackages: const <String>{game}),
        HiddenReason.builtin,
      );
    });

    test('whitelist mode: sensitive ON the list is still builtin', () {
      // The owner cannot whitelist a payment app into
      // streaming: the baseline outranks the list.
      expect(
        hiddenReasonFor(
            packageName: alipay,
            whitelistMode: true,
            listedPackages: const <String>{alipay}),
        HiddenReason.builtin,
      );
    });
  });

  group('own package is always exempt', () {
    test('blacklist mode, even if listed', () {
      expect(
        hiddenReasonFor(
            packageName: ownPackage,
            whitelistMode: false,
            listedPackages: const <String>{ownPackage}),
        HiddenReason.none,
      );
    });

    test('whitelist mode, even if unlisted', () {
      expect(
        hiddenReasonFor(
            packageName: ownPackage,
            whitelistMode: true,
            listedPackages: const <String>{}),
        HiddenReason.none,
      );
    });
  });

  group('blacklist mode', () {
    test('listed is hidden, unlisted streams', () {
      expect(
        hiddenReasonFor(
            packageName: game,
            whitelistMode: false,
            listedPackages: const <String>{game}),
        HiddenReason.listed,
      );
      expect(
        hiddenReasonFor(
            packageName: chat,
            whitelistMode: false,
            listedPackages: const <String>{game}),
        HiddenReason.none,
      );
    });

    test('empty list hides nothing', () {
      expect(
        hiddenReasonFor(
            packageName: game,
            whitelistMode: false,
            listedPackages: const <String>{}),
        HiddenReason.none,
      );
    });
  });

  group('whitelist mode', () {
    test('listed streams, unlisted is hidden', () {
      expect(
        hiddenReasonFor(
            packageName: game,
            whitelistMode: true,
            listedPackages: const <String>{game}),
        HiddenReason.none,
      );
      expect(
        hiddenReasonFor(
            packageName: chat,
            whitelistMode: true,
            listedPackages: const <String>{game}),
        HiddenReason.listed,
      );
    });

    test('empty list hides everything but the baseline exemptions', () {
      expect(
        hiddenReasonFor(
            packageName: launcher,
            whitelistMode: true,
            listedPackages: const <String>{}),
        HiddenReason.listed,
      );
    });
  });
}
