import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tuxunassist/app_settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('streamQualityLabel names the three tiers, falls back raw', () {
    expect(AppSettings.streamQualityLabel(480), '流畅（480）');
    expect(AppSettings.streamQualityLabel(540), '标准（540）');
    expect(AppSettings.streamQualityLabel(720), '清晰（720）');
    expect(AppSettings.streamQualityLabel(999), '999');
  });

  // The persistence ledger (v0.6.116): each AppSettings key's
  // default lives in exactly one place — its getter — and every
  // setter writes the type its getter reads. These two tests pin
  // both facts behaviourally so a future edit cannot drift them.
  group('persistence ledger defaults and roundtrips', () {
    setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

    test('empty store yields the ledgered defaults', () async {
      expect(await AppSettings.deviceName(), '');
      expect(await AppSettings.streamWidth(), 540);
      expect(await AppSettings.keepScreenOn(), isFalse);
      expect(await AppSettings.shizukuPromptOnLaunch(), isTrue);
      // Empty custom name falls back to the system name.
      expect(await AppSettings.effectiveDeviceName('系统名'), '系统名');
    });

    test('setters roundtrip through the typed getters', () async {
      await AppSettings.setDeviceName('  妈妈的手机  ');
      await AppSettings.setStreamWidth(720);
      await AppSettings.setKeepScreenOn(true);
      await AppSettings.setShizukuPromptOnLaunch(false);
      // The name setter trims surrounding whitespace.
      expect(await AppSettings.deviceName(), '妈妈的手机');
      expect(await AppSettings.streamWidth(), 720);
      expect(await AppSettings.keepScreenOn(), isTrue);
      expect(await AppSettings.shizukuPromptOnLaunch(), isFalse);
      expect(await AppSettings.effectiveDeviceName('系统名'), '妈妈的手机');
    });
  });
}
